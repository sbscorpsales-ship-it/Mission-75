from pathlib import Path

root = Path(__file__).resolve().parents[2]
main = (root / "android/app/src/main/java/com/paramitsolutions/gativx/MainActivity.kt").read_text()
screens = (root / "android/app/src/main/java/com/paramitsolutions/gativx/GativxPremiumScreens.kt").read_text()

checks = [
    ("Six fixed primary destinations", all(f'"{name}" to' in main for name in ("Home", "Activity", "Community", "Guru", "Mission", "Profile"))),
    ("Persistent Day/Night preference", "getSharedPreferences(\"gativx_appearance\"" in main and 'putBoolean("day_mode", it)' in main),
    ("Warm ivory and midnight navy theme palettes", "lightColorScheme(" in main and "darkColorScheme(" in main and "0xFFFFF8F2" in main and "0xFF0B1115" in main),
    ("Orange GATIVX accent", "BRAND_ORANGE_ARGB" in main and "0xFFFF7A1A" in screens),
    ("Dedicated Guru, Community, Discover and Progress screens", all(f"fun {name}(" in screens for name in ("GativxGuruScreen", "GativxCommunityScreen", "GativxDiscoverScreen", "GativxProgressScreen"))),
    ("Discover links to YouTube and YouTube Music", "youtube.com/results?search_query=" in screens and "music.youtube.com/search?q=" in screens),
    ("Community avoids fabricated live content", "No sample members, fake posts or invented activity" in screens),
    ("Guru does not claim a connected AI service", "A connected conversational AI service is not yet enabled" in screens),
    ("Measured-only Progress screen", "No percentage or trend is inferred from a single reading." in screens),
    ("Full GATIVX acronym and Param IT Solutions attribution", "GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL" in main and "Param IT Solutions" in main),
]

failed = [name for name, passed in checks if not passed]
for name, passed in checks:
    print(("PASS" if passed else "FAIL") + ": " + name)
if failed:
    raise SystemExit("Android premium UI contract failed: " + ", ".join(failed))
print("PASS: Android premium UI contract")
