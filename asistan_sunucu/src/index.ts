import { createRemoteJWKSet, jwtVerify } from "jose";
import { z } from "zod";
import { SISTEM_METNI } from "./bilgi";

/**
 * Yardım Eli asistan sunucusu (Cloudflare Worker, ücretsiz plan).
 * Uygulama, Firebase oturum jetonuyla birlikte son mesajları gönderir; sunucu jetonu doğrular,
 * kullanıcı başına gizli mesaj sınırını uygular ve Cloudflare Workers AI'daki açık kaynak bir modelden
 * (ücretsiz günlük kullanım hakkı) yapılandırılmış bir cevap alır. Kart tanımlı olmadığı sürece
 * günlük hak dolunca istekler hata verir, ücret çıkmaz; uygulama o zaman hazır cevaplara döner.
 */

interface Env {
  AI: Ai;
  SINIR: KVNamespace;
  FIREBASE_PROJE: string;
  SINIR_MESAJ: string;
  SINIR_PENCERE_SAAT: string;
  MODEL: string;
}

const SINIR_CEVABI =
  "Şu anda size yardımcı olamıyoruz. Lütfen bir süre sonra tekrar deneyin. " +
  "Acil bir sorununuz varsa destek talebi açabilirsiniz.";
const HATA_CEVABI = "Şu anda size yardımcı olamıyoruz. Lütfen biraz sonra tekrar deneyin.";

const DESTEK_KONULARI = ["Hata bildirimi", "Hesap sorunu", "Öneri", "Diğer"] as const;
const ISLEMLER = ["yok", "gonullu_basvuru", "dogrulama", "gorev_kurallari", "kullanim_sartlari", "aydinlatma", "destek_taleplerim"] as const;

// Google'ın Firebase oturum jetonlarını imzaladığı anahtarlar (jose önbelleğe alır)
const FIREBASE_ANAHTARLARI = createRemoteJWKSet(
  new URL("https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"),
);

// Modelden istenen cevap biçimi (JSON şeması)
const CEVAP_SEMASI = {
  type: "object",
  properties: {
    cevap: { type: "string" },
    destek: { type: "boolean" },
    destekKonusu: { type: "string", enum: DESTEK_KONULARI },
    islem: { type: "string", enum: ISLEMLER },
  },
  required: ["cevap", "destek", "destekKonusu", "islem"],
} as const;

const BICIM_TALIMATI = `

<cikti_bicimi>
Cevabını YALNIZCA tek bir JSON nesnesi olarak ver, öncesine ya da sonrasına hiçbir şey yazma:
{"cevap": "kullanıcıya gösterilecek Türkçe metin", "destek": true veya false, "destekKonusu": "Hata bildirimi" | "Hesap sorunu" | "Öneri" | "Diğer", "islem": "yok" | "gonullu_basvuru" | "dogrulama" | "gorev_kurallari" | "kullanim_sartlari" | "aydinlatma" | "destek_taleplerim"}
"cevap" metni doğal, akıcı ve dilbilgisi açısından doğru bir Türkçe olmalı.
</cikti_bicimi>`;

const Istek = z.object({
  mesajlar: z
    .array(z.object({ rol: z.enum(["kullanici", "asistan"]), metin: z.string().min(1).max(1500) }))
    .min(1)
    .max(20),
  baglam: z
    .object({ rol: z.string().max(20).optional(), hesapOnayli: z.boolean().optional(), ad: z.string().max(60).optional() })
    .optional(),
});

function json(veri: unknown, durum = 200): Response {
  return new Response(JSON.stringify(veri), {
    status: durum,
    headers: { "content-type": "application/json; charset=utf-8" },
  });
}

async function oturumuDogrula(istek: Request, env: Env): Promise<string | null> {
  const baslik = istek.headers.get("authorization") ?? "";
  const jeton = baslik.startsWith("Bearer ") ? baslik.slice(7) : "";
  if (!jeton) return null;
  try {
    const { payload } = await jwtVerify(jeton, FIREBASE_ANAHTARLARI, {
      issuer: `https://securetoken.google.com/${env.FIREBASE_PROJE}`,
      audience: env.FIREBASE_PROJE,
    });
    return typeof payload.sub === "string" && payload.sub ? payload.sub : null;
  } catch {
    return null;
  }
}

/** Kullanıcı başına pencere: ilk mesajdan itibaren PENCERE saat içinde en fazla N mesaj. */
async function sinirKontrol(uid: string, env: Env): Promise<boolean> {
  const enFazla = Number(env.SINIR_MESAJ) || 100;
  const pencereMs = (Number(env.SINIR_PENCERE_SAAT) || 5) * 3600_000;
  const anahtar = `s:${uid}`;
  const simdi = Date.now();
  const kayit = await env.SINIR.get<{ bas: number; sayi: number }>(anahtar, "json");
  let bas = simdi;
  let sayi = 0;
  if (kayit && simdi - kayit.bas < pencereMs) {
    bas = kayit.bas;
    sayi = kayit.sayi;
  }
  if (sayi >= enFazla) return false;
  const kalanSn = Math.max(60, Math.ceil((bas + pencereMs - simdi) / 1000));
  await env.SINIR.put(anahtar, JSON.stringify({ bas, sayi: sayi + 1 }), { expirationTtl: kalanSn });
  return true;
}

function baglamMetni(b: z.infer<typeof Istek>["baglam"]): string {
  if (!b) return "";
  const rol = b.rol === "gonullu" ? "onaylı gönüllü" : b.rol === "yonetici" ? "yönetici" : "ihbarcı (standart kullanıcı)";
  return (
    "\n\n<kullanici_bilgisi>\n" +
    `Rol: ${rol}\n` +
    `Hesap onaylı mı: ${b.hesapOnayli === false ? "hayır (e-posta doğrulaması bekleniyor)" : "evet"}\n` +
    (b.ad ? `Adı: ${b.ad}\n` : "") +
    "</kullanici_bilgisi>"
  );
}

/** Model çıktısını uygulamanın beklediği biçime çevirir; JSON bozuksa metni olduğu gibi kullanır. */
function cevabiCoz(ham: unknown) {
  let v: Record<string, unknown> | null = null;
  if (ham && typeof ham === "object") v = ham as Record<string, unknown>;
  else if (typeof ham === "string") {
    const bas = ham.indexOf("{");
    const son = ham.lastIndexOf("}");
    if (bas >= 0 && son > bas) {
      try {
        v = JSON.parse(ham.slice(bas, son + 1));
      } catch {
        v = null;
      }
    }
    if (!v && ham.trim()) v = { cevap: ham.trim() };
  }
  const cevap = typeof v?.cevap === "string" ? v.cevap.trim() : "";
  if (!cevap) return null;
  return {
    cevap,
    destek: v?.destek === true,
    destekKonusu: DESTEK_KONULARI.includes(v?.destekKonusu as never) ? v?.destekKonusu : "Diğer",
    islem: ISLEMLER.includes(v?.islem as never) ? v?.islem : "yok",
  };
}

export default {
  async fetch(istek: Request, env: Env): Promise<Response> {
    const url = new URL(istek.url);
    if (istek.method !== "POST" || url.pathname !== "/sor") return json({ hata: "bulunamadi" }, 404);

    const uid = await oturumuDogrula(istek, env);
    if (!uid) return json({ hata: "oturum" }, 401);

    let veri: z.infer<typeof Istek>;
    try {
      veri = Istek.parse(await istek.json());
    } catch {
      return json({ hata: "istek" }, 400);
    }
    if (veri.mesajlar[veri.mesajlar.length - 1].rol !== "kullanici") return json({ hata: "istek" }, 400);

    // Sınır aşıldıysa kullanıcıya sebebi söylenmez
    if (!(await sinirKontrol(uid, env))) {
      return json({ cevap: SINIR_CEVABI, destek: true, destekKonusu: "Diğer", islem: "yok", sinir: true });
    }

    const ilk = veri.mesajlar.findIndex((m) => m.rol === "kullanici");
    const mesajlar = [
      { role: "system", content: SISTEM_METNI + baglamMetni(veri.baglam) + BICIM_TALIMATI },
      ...veri.mesajlar.slice(ilk).map((m) => ({ role: m.rol === "kullanici" ? "user" : "assistant", content: m.metin })),
    ];

    try {
      // Model adı wrangler.toml'daki MODEL değişkeninden gelir
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const sonuc = (await (env.AI as any).run(env.MODEL, {
        messages: mesajlar,
        max_tokens: 700,
        temperature: 0.4,
        response_format: { type: "json_schema", json_schema: CEVAP_SEMASI },
        // Düşünme kapalı: hızlı cevap, ücretsiz hak daha az harcanır
        chat_template_kwargs: { enable_thinking: false },
      })) as { response?: unknown; choices?: { message?: { content?: unknown } }[] };
      // Bazı modeller { response }, bazıları OpenAI biçiminde { choices } döner
      const c = cevabiCoz(sonuc?.response ?? sonuc?.choices?.[0]?.message?.content);
      if (!c) throw new Error("bos cevap");
      return json(c);
    } catch (e) {
      // Günlük ücretsiz hakkın dolması dahil her hata kullanıcıya aynı görünür; uygulama hazır cevaplara döner
      console.error("Yapay zekâ hatası", e instanceof Error ? e.message : e);
      return json({ cevap: HATA_CEVABI, destek: false, destekKonusu: "Diğer", islem: "yok", hata: true }, 503);
    }
  },
} satisfies ExportedHandler<Env>;
