import SwiftUI

// MARK: - Alt Sayfa 5: Ayarlar Rehberi
struct SettingsGuideSubpage: View {
    private struct GuideItem: Identifiable {
        let id = UUID()
        let name: String
        let summary: String
    }

    private struct GuideGroup: Identifiable {
        let id = UUID()
        let title: String
        let icon: String
        let color: Color
        let items: [GuideItem]
    }

    private let groups: [GuideGroup] = [
        GuideGroup(
            title: "Görünüm, Tema ve Özelleştirme",
            icon: "paintpalette.fill",
            color: .purple,
            items: [
                GuideItem(name: "Okuma ve Kütüphane Teması", summary: "Okuma ekranının ve belge listesinin Açık, Sepya veya Koyu görünümünü birbirinden bağımsız seçebilirsin."),
                GuideItem(name: "Vurgu Rengi", summary: "Okunan kelimenin üzerinde görünen fosforlu işaretin rengini belirler."),
                GuideItem(name: "Ekranı Açık Tut ve Dokunsal Geri Bildirim", summary: "Dinleme sırasında ekranın kapanmasını engeller ve önemli adımlarda hafif titreşim verir."),
                GuideItem(name: "Odak Modu ve Küçük Kart", summary: "Sade metin akışının yazı tipini, boyutunu ve diğer uygulamalarda yüzen küçük kartın görünümünü özelleştirir.")
            ]
        ),
        GuideGroup(
            title: "Ses, Dil ve Erişilebilirlik",
            icon: "waveform.and.magnifyingglass",
            color: .blue,
            items: [
                GuideItem(name: "Ses Motoru ve Okuma Dili", summary: "Konuşmayı yazıya çeviren motoru ve belgenin dilini seçersin. Doğru dil seçimi kelime yakalama hızını artırır."),
                GuideItem(name: "Cihaz İçi Tanıma ve Sınıf Modu", summary: "Apple motorunu internet olmadan çalıştırmanı ve uzaktaki konuşmacıyı daha net duymanı sağlar."),
                GuideItem(name: "Telaffuz Profili ve Tolerans", summary: "Takibin ne kadar sıkı veya esnek olacağını belirler. Uyarlanabilir seçilirse eşleşme eşiğini ve gecikmeyi ince ayarlayabilirsin."),
                GuideItem(name: "Gürültü Bastırma, Yeniden Kilitlen ve İleri Bakış", summary: "Arka plan seslerini azaltır, takip koparsa doğru yeri otomatik bulur ve kaç kelime ilerisinin taranacağını belirler.")
            ]
        ),
        GuideGroup(
            title: "Okuma Akışı ve Sayfa Takibi",
            icon: "arrow.up.and.down.text.horizontal",
            color: .teal,
            items: [
                GuideItem(name: "Otomatik Kaydırma", summary: "Okuma ilerledikçe sayfayı kendiliğinden aşağı kaydırır. Elle kaydırırsan 3 saniye boyunca seni bölmez."),
                GuideItem(name: "Kaydırma Modu ve Akıcılığı", summary: "Sayfanın satır satır mı yoksa yumuşak mı kayacağını ve kaydırma hızını ayarlar."),
                GuideItem(name: "Yakınlaştırma", summary: "Okunan satırı daha rahat görmen için PDF'yi otomatik yakınlaştırır.")
            ]
        ),
        GuideGroup(
            title: "Sıra ve İsim Uyarısı",
            icon: "bell.badge.fill",
            color: .orange,
            items: [
                GuideItem(name: "Tetik Kelimeler", summary: "Adını veya takip etmek istediğin kelimeleri eklersin. Duyulduğunda telefon titreşir ve bildirim verir."),
                GuideItem(name: "Gemini Akıllı Algılama", summary: "Ses motoru adını biraz eksik veya farklı duysa bile bağlamdan anlayıp seni uyarmaya yardımcı olur."),
                GuideItem(name: "Uyarı ve Titreşimi Test Et", summary: "Gerçek dersten önce bildirim ve titreşimin sorunsuz çalıştığını kontrol etmeni sağlar.")
            ]
        ),
        GuideGroup(
            title: "Veri ve Yedekleme",
            icon: "externaldrive.badge.icloud",
            color: .green,
            items: [
                GuideItem(name: "Yedekle ve Geri Yükle", summary: "Tüm ayarlarını, okuma geçmişini ve kelime defterini tek bir dosya olarak kaydedip başka bir zaman geri yükleyebilirsin.")
            ]
        ),
        GuideGroup(
            title: "Bağlantılar, Anahtarlar ve Demo",
            icon: "key.fill",
            color: .indigo,
            items: [
                GuideItem(name: "Servis Anahtarları ve Kelime Anlamı", summary: "Deepgram ve Gemini anahtarlarını güvenle saklamanı, kelimelerin bağlamsal anlamını otomatik almanı sağlar."),
                GuideItem(name: "Demo Modu", summary: "Mikrofon kullanmadan okuma akışını ve kelime atlama davranışını denemeni sağlar.")
            ]
        )
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.teal)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hangi Ayar Ne İşe Yarar?")
                            .font(.subheadline.weight(.semibold))
                        Text("Uygulamadaki tüm ayarların kısa ve sade özetini aşağıda bulabilirsin.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                        )
                )

                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: group.icon)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 25, height: 25)
                                .background(group.color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                            Text(group.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(group.items.enumerated()), id: \.element.id) { idx, item in
                                if idx > 0 {
                                    Divider()
                                        .opacity(0.45)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(item.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineSpacing(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(15)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                            .overlay(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                            )
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Kullanım Rehberi")
        .navigationBarTitleDisplayMode(.inline)
    }
}
