# App Store listing

Source text for App Store Connect. Limits: name 30, subtitle 30, keywords 100, promotional text 170.

- Bundle ID `com.lutfullahkabalak.prayertimes`, SKU `prayertimes-mac`, primary language English (U.S.)
- Category Lifestyle, free, all countries
- Privacy: Data Not Collected. Policy: https://lutfullahkabalak.github.io/prayer-times-for-mac/privacy.html
- Support: https://github.com/lutfullahkabalak/prayer-times-for-mac/issues
- Marketing: https://lutfullahkabalak.github.io/prayer-times-for-mac/
- Copyright: 2026 Lütfullah Kabalak
- Screenshots: `SNAPSHOT_MANUAL=1 scripts/snapshots.sh <captures> tr,en,ar`, then `scripts/appstore-screenshots.py <captures> <output>`

## English (U.S.)

**Name:** Prayer Times: Menu Bar
**Subtitle:** Live countdown and reminders
**Keywords:** salah,namaz,adhan,azan,muslim,islam,fajr,dhuhr,asr,maghrib,isha,diyanet,hijri,imsak,ramadan
**Promotional text:** The current prayer and the time remaining, always in sight in your menu bar.

**Description:**

Prayer Times keeps the current prayer and the time remaining in your menu bar. Click it to see all six times of the day.

MENU BAR
• Current prayer with a live countdown, or the time of the next prayer
• Choose the icon, the prayer name and what the time shows

PANEL
• Four views: Cards, List, Boxes and Sky
• Progress through the current prayer period
• Gregorian and Hijri dates
• Follows light and dark appearance

REMINDERS
• A notification at prayer time, 5 to 60 minutes before, or both
• Set separately for each prayer, including sunrise

LOCATION
• Finds your city automatically, or choose country, province and district yourself
• Times are saved, so they stay available without a connection

LANGUAGES
14 languages with right-to-left layout for Arabic, Persian and Urdu.

PRIVACY
No account, no ads, no tracking.

Prayer times are based on data published by the Presidency of Religious Affairs of Türkiye (Diyanet) and are provided by an independent service. This app is not affiliated with or endorsed by Diyanet.

## Turkish

**Name:** Namaz Vakitleri: Menü Çubuğu
**Subtitle:** Canlı geri sayım ve hatırlatma
**Keywords:** ezan,namaz,vakit,diyanet,imsak,iftar,sahur,imsakiye,ramazan,hicri,takvim,öğle,ikindi,akşam,yatsı
**Promotional text:** Şu anki vakit ve kalan süre, menü çubuğunda her an gözünün önünde.

**Description:**

Prayer Times, şu anki namaz vaktini ve kalan süreyi menü çubuğunda gösterir. Tıkladığında günün altı vaktini görürsün.

MENÜ ÇUBUĞU
• Şu anki vakit ve canlı geri sayım ya da bir sonraki vaktin saati
• Simgeyi, vakit adını ve gösterilecek zamanı sen seçersin

PANEL
• Dört görünüm: Kartlar, Liste, Kutular ve Gökyüzü
• İçinde bulunduğun vaktin ne kadarının geçtiği
• Miladi ve hicri tarih
• Açık ve koyu görünüme uyum

HATIRLATMALAR
• Vakit girince, 5–60 dakika önce ya da ikisinde birden bildirim
• Güneş dahil her vakit için ayrı ayar

KONUM
• Şehrini kendiliğinden bulur; istersen ülke, il ve ilçeyi elle seçersin
• Vakitler kaydedilir, bağlantı yokken de görünür

DİLLER
14 dil; Arapça, Farsça ve Urduca için sağdan sola yerleşim.

GİZLİLİK
Hesap yok, reklam yok, takip yok.

Vakitler, Diyanet İşleri Başkanlığı'nın yayımladığı verilere dayanır ve bağımsız bir servisten alınır. Bu uygulamanın Diyanet ile bir bağı yoktur ve Diyanet tarafından onaylanmamıştır.

## Notes for App Review

This is a menu bar app (LSUIElement), so it has no Dock icon and no main window. After launch, look for the prayer name and countdown on the right side of the menu bar.

- Left-click the item to open the panel with today's prayer times. The "…" button changes the view and opens Settings.
- Right-click the item for the command menu, including Settings and Quit.
- If the menu bar is full and the item is hidden, open the app again from Finder: Settings opens instead.

Location is optional. If it is denied, the app shows Istanbul, and any city can be chosen in Settings > Location. No account is needed.
