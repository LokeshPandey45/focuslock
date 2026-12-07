import 'package:flutter/material.dart';

import '../../shared/models/models.dart';

/// Text for the in-app tour and help articles, in Hinglish and English.
class TourCard {
  final IconData icon;
  final String titleHi, bodyHi, titleEn, bodyEn;
  const TourCard(this.icon, this.titleHi, this.bodyHi, this.titleEn, this.bodyEn);
}

List<TourCard> tourFor(UserMode mode, {required bool androidBlocking}) {
  final kid = mode.isChild;
  return [
    TourCard(
      Icons.lock_clock_rounded,
      'FocusLock mein swagat hai',
      kid
          ? 'Ye app padhai ke time games aur videos band rakhta hai, aur padhai poori karne pe stars deta hai.'
          : 'Padhai ya kaam ke time distracting apps band, aur saath mein plan ki aaj kya karna hai.',
      'Welcome to FocusLock',
      kid
          ? 'This app keeps games and videos closed during study time and gives stars when you finish.'
          : 'Distracting apps stay closed while you study or work, and you always know what to do next.',
    ),
    TourCard(
      Icons.block_rounded,
      'Apps block karna',
      androidBlocking
          ? 'Settings → Manage blocked apps: tick kiya = block, tick hataya = allow. Blocked app khologe to block screen aayegi.'
          : 'App blocking Android app mein chalti hai. Yahan timer, planner aur stats chalenge.',
      'Blocking apps',
      androidBlocking
          ? 'Settings → Manage blocked apps: ticked = blocked, unticked = allowed. Open a blocked app and the block screen appears.'
          : 'App blocking works in the Android app. Here you get the timer, planner and stats.',
    ),
    TourCard(
      Icons.timer_rounded,
      'Focus session',
      kid
          ? '"Start study time" dabao. Timer chalega, apps band rahenge, aur beech mein apne aap chhota break milega.'
          : 'Home → Start Focus → time aur type chuno. Strict mode ON ho to session beech mein band nahi hoga.',
      'Focus sessions',
      kid
          ? 'Tap "Start study time". The timer runs, apps stay closed, and short breaks come automatically.'
          : 'Home → Start Focus → pick length and type. With strict mode on, a session cannot be stopped early.',
    ),
    TourCard(
      Icons.headphones_rounded,
      'Focus sounds',
      kid
          ? 'Padhte waqt Om, baarish ya halki noise chala sakte ho.'
          : 'Binaural beats (6–40 Hz, headphones ke saath), Om chant, brown/pink noise aur rain. Start Focus mein "Focus sound" chuno.',
      'Focus sounds',
      kid
          ? 'Play Om, rain or soft noise while you study.'
          : 'Binaural beats (6–40 Hz, with headphones), Om chant, brown/pink noise and rain. Pick one under "Focus sound" in Start Focus.',
    ),
    if (kid)
      const TourCard(
        Icons.star_rounded,
        'Homework aur stars',
        'Homework tick karo to +3 stars. Stars se rewards milte hain, jaise cartoon time. Rewards parent approve karte hain.',
        'Homework and stars',
        'Tick homework for +3 stars. Stars buy rewards like cartoon time. A parent approves each reward.',
      )
    else
      TourCard(
        Icons.route_rounded,
        mode == UserMode.work ? 'Tasks aur goals' : 'Roadmap aur smart planner',
        mode == UserMode.work
            ? 'Planner mein aaj ke kaam ki checklist, Goals mein certification ya learning goal. Deep work session task se hi shuru karo.'
            : 'Goals → goal banao → subjects aur topics jodo → "Create study plan". App exam date tak din-wise plan bana dega.',
        mode == UserMode.work ? 'Tasks and goals' : 'Roadmap and smart planner',
        mode == UserMode.work
            ? 'Keep today\'s checklist in Planner and certification or learning goals in Goals. Start deep work from any task.'
            : 'Goals → create a goal → add subjects and topics → "Create study plan". You get a day-by-day plan until the exam.',
      ),
    if (kid)
      const TourCard(
        Icons.family_restroom_rounded,
        'Parent ke liye',
        'Parent dashboard PIN se khulta hai: progress, blocked apps, schedules, break settings aur weekly report.',
        'For parents',
        'The parent dashboard opens with the PIN: progress, blocked apps, schedules, break settings and a weekly report.',
      )
    else
      const TourCard(
        Icons.insights_rounded,
        'Stats aur schedules',
        'Stats mein focus time aur blocked attempts. Settings → Schedules se tay samay pe apne aap blocking.',
        'Stats and schedules',
        'Stats show focus time and blocked attempts. Settings → Schedules blocks apps automatically at set times.',
      ),
    TourCard(
      Icons.shield_rounded,
      'Blocker ko chalu rakho',
      androidBlocking
          ? 'Settings → Keep FocusLock running: battery "No restrictions", autostart ON aur recents mein app lock. Backup bhi lete raho.'
          : 'Settings → Backup to file se apna data safe rakho.',
      'Keep the blocker running',
      androidBlocking
          ? 'Settings → Keep FocusLock running: battery "No restrictions", autostart on and lock the app in recents. Take backups too.'
          : 'Keep your data safe with Settings → Backup to file.',
    ),
  ];
}

class HelpArticle {
  final IconData icon;
  final String titleHi, titleEn;
  final List<String> stepsHi, stepsEn;
  const HelpArticle(this.icon, this.titleHi, this.titleEn, this.stepsHi, this.stepsEn);
}

const helpArticles = <HelpArticle>[
  HelpArticle(Icons.play_circle_rounded, 'Focus session kaise shuru karein', 'Start a focus session', [
    'Home pe "Start Focus" dabao.',
    'Time chuno (15–90 min ya Custom) aur session type chuno.',
    'Chaho to subject, goal aur focus sound chuno.',
    '"Start" dabao. Session khatam hone pe points milte hain.',
  ], [
    'Tap "Start Focus" on Home.',
    'Pick a length (15–90 min or Custom) and a session type.',
    'Optionally pick a subject, a goal and a focus sound.',
    'Tap "Start". You earn points when the session ends.',
  ]),
  HelpArticle(Icons.block_rounded, 'Kaun sa app block ho', 'Choose which apps are blocked', [
    'Settings → Manage blocked apps kholo.',
    'Jo app block karna hai uspe tick lagao, baaki se tick hatao.',
    '"Save selection" dabao.',
    'Bachche ki list Parent dashboard → Blocked apps se badlo (PIN chahiye).',
  ], [
    'Open Settings → Manage blocked apps.',
    'Tick the apps to block and untick the rest.',
    'Tap "Save selection".',
    'Change a child\'s list from Parent dashboard → Blocked apps (PIN needed).',
  ]),
  HelpArticle(Icons.schedule_rounded, 'Automatic schedule', 'Automatic schedules', [
    'Settings → Schedules → Add schedule.',
    'Naam, din aur samay chuno. Raat ka schedule (11 PM–6 AM) bhi chalega.',
    'Us samay apps apne aap block honge, session shuru kiye bina bhi.',
  ], [
    'Settings → Schedules → Add schedule.',
    'Pick a name, days and times. Overnight schedules (11 PM–6 AM) work too.',
    'Apps are blocked at those times even without starting a session.',
  ]),
  HelpArticle(Icons.shield_rounded, 'Strict mode', 'Strict mode', [
    'Settings → Strict mode ON karo.',
    'Ab session beech mein na pause hoga, na band.',
    'Blocking ke dauraan FocusLock ki settings aur uninstall page bhi block rehte hain.',
  ], [
    'Turn on Settings → Strict mode.',
    'Sessions can no longer be paused or stopped early.',
    'While blocking is active, FocusLock\'s settings and uninstall page are blocked too.',
  ]),
  HelpArticle(Icons.headphones_rounded, 'Focus sounds', 'Focus sounds', [
    'Settings → Focus sounds, ya Start Focus mein "Focus sound".',
    '▶ dabake pehle suno, phir chuno.',
    'Binaural beats sirf headphones se kaam karte hain.',
    'Session ke dauraan neeche se sound badlo, mute karo ya volume badlo.',
  ], [
    'Settings → Focus sounds, or "Focus sound" in Start Focus.',
    'Tap ▶ to listen, then pick one.',
    'Binaural beats only work with headphones.',
    'During a session, change the sound, mute it or set the volume at the bottom.',
  ]),
  HelpArticle(Icons.route_rounded, 'Goal aur smart plan', 'Goals and the smart plan', [
    'Goals → + Goal: title, type aur exam/target date.',
    'Goal kholo → subjects jodo → har subject mein topics aur andaazan time.',
    '"Create study plan until target date" dabao.',
    'Planner tab mein roz ke tasks dikhenge. Topic poora hone pe tick karo.',
  ], [
    'Goals → + Goal: title, type and exam/target date.',
    'Open the goal → add subjects → add topics with estimated time.',
    'Tap "Create study plan until target date".',
    'Daily tasks appear in Planner. Tick topics as you finish them.',
  ]),
  HelpArticle(Icons.family_restroom_rounded, 'Bachche ka profile aur parent PIN', 'Child profile and parent PIN', [
    'Settings → Profiles → Add profile → Primary ya Middle School.',
    'Parent PIN banao. Ye blocked apps, schedules aur session rokne ko protect karta hai.',
    'Parent dashboard se break, daily target aur rewards set karo.',
  ], [
    'Settings → Profiles → Add profile → Primary or Middle School.',
    'Create the parent PIN. It protects blocked apps, schedules and stopping a session.',
    'Set breaks, daily target and rewards from the Parent dashboard.',
  ]),
  HelpArticle(Icons.bedtime_off_rounded, 'Neend aaye to: Neend Bhagao', 'Feeling sleepy: Neend Bhagao', [
    'Focus session mein "Neend aa rahi hai? Neend Bhagao" dabao. Timer chalta rehta hai.',
    'Brain game: pehle chhota reflex check, phir 30 sec ka Color Trap, Reflex Tap ya Maths Rush, phir dobara check. Pehle aur baad ka alertness score dikhega.',
    'Shake workout: phone 30 baar hilao, khade hoke stretch karo, paani piyo.',
    'Settings → "Still awake?" checks ON karo: har 8–12 min pe surprise check. 15 sec mein jawab nahi diya to alarm, jo phone hilane pe hi band hoga.',
  ], [
    'In a focus session tap "Feeling sleepy? Neend Bhagao". The timer keeps running.',
    'Brain game: a short reflex check, a 30-second Color Trap, Reflex Tap or Maths Rush, then a second check. You see your alertness before and after.',
    'Shake workout: shake the phone 30 times, stand, stretch and drink water.',
    'Turn on Settings → "Still awake?" checks: a surprise check every 8–12 minutes. No answer in 15 seconds starts an alarm that stops only when you shake the phone.',
  ]),
  HelpArticle(Icons.lock_rounded, 'Bachche ke liye 24 ghante lock aur free time', 'Kids: 24-hour lock and free time', [
    'Child profile mein "Always block" pehle se ON hota hai: YouTube, games, Instagram din bhar band.',
    'Parent dashboard (PIN) → "Free time 15/30/60 min" dabao. Time khatam hote hi apps phir lock.',
    'Chrome ya dusre browser mein youtube.com, instagram.com bhi block hote hain.',
    'FocusLock band ya uninstall karna ho to pehle Free time do, phir Settings mein jao.',
  ], [
    'Child profiles have "Always block" on: YouTube, games and Instagram stay closed all day.',
    'Parent dashboard (PIN) → "Free time 15/30/60 min". When it ends, apps lock again.',
    'youtube.com, instagram.com and similar sites are blocked in Chrome and other browsers too.',
    'To turn FocusLock off or uninstall it, give free time first, then open Settings.',
  ]),
  HelpArticle(Icons.account_balance_rounded, 'Bank app nahi khul raha (iMobile, UPI)', 'Banking app won\'t open (iMobile, UPI)', [
    'Kuch bank apps Accessibility wale apps ke saath khulne se mana karte hain.',
    'Settings → Blocking mode → "Bank-safe" chuno.',
    'Usage access aur "Display over other apps" allow karo.',
    'Accessibility mein FocusLock App Blocker OFF karo. Ab bank app khulega aur blocking bhi chalegi.',
  ], [
    'Some banking apps refuse to open while an Accessibility app is on.',
    'Settings → Blocking mode → choose "Bank-safe".',
    'Allow Usage access and "Display over other apps".',
    'Turn off FocusLock App Blocker in Accessibility. The bank app opens and blocking keeps working.',
  ]),
  HelpArticle(Icons.admin_panel_settings_rounded, 'Parent Lock: bachcha settings band na kar paye', 'Parent Lock: kids can\'t turn it off', [
    'Bachche ke profile mein FocusLock ki Settings, Profiles, Schedules, Blocked apps aur Sounds PIN se hi khulte hain.',
    'App band hote hi ya phone rakhte hi Parent area phir lock ho jaata hai. Settings mein "Lock" se turant lock karo.',
    'Parent dashboard → "Block phone Settings" ON karo: lock ke dauraan bachcha phone ki Settings app nahi khol payega.',
    'Aapko phone Settings chahiye to pehle Free time do.',
  ], [
    'On a child profile, FocusLock Settings, Profiles, Schedules, Blocked apps and Sounds open only with the PIN.',
    'The parent area locks again when the app leaves the screen. Tap "Lock" in Settings to lock at once.',
    'Parent dashboard → "Block phone Settings": while apps are locked, the child cannot open the phone\'s Settings app.',
    'Need phone Settings yourself? Give free time first.',
  ]),
  HelpArticle(Icons.gpp_maybe_rounded, '"App was denied access" / Restricted setting', '"App was denied access" / Restricted setting', [
    'Accessibility mein FocusLock ON karte waqt ye popup aaye to Close dabao.',
    'Settings → Apps → FocusLock → upar ⋮ → "Allow restricted settings" → phone ka PIN daalo.',
    'Ab Accessibility → FocusLock App Blocker ON karo.',
    'Option na dikhe to pehle ek baar toggle dabake popup dekho, phir dobara App info kholo.',
  ], [
    'If this popup appears while turning FocusLock on in Accessibility, tap Close.',
    'Settings → Apps → FocusLock → ⋮ (top right) → "Allow restricted settings" → enter your phone PIN.',
    'Now turn on Accessibility → FocusLock App Blocker.',
    'If the option is missing, tap the toggle once to see the popup, then open App info again.',
  ]),
  HelpArticle(Icons.battery_charging_full_rounded, '"Close all apps" ke baad bhi blocking', 'Blocking after "Close all apps"', [
    'Settings → Keep FocusLock running kholo.',
    'Battery "No restrictions" aur Autostart ON karo.',
    'Recent apps mein FocusLock ko lock karo.',
    'Always-on protection ON rakho (chhoti notification dikhegi).',
  ], [
    'Open Settings → Keep FocusLock running.',
    'Set battery to "No restrictions" and turn Autostart on.',
    'Lock FocusLock in recent apps.',
    'Keep Always-on protection on (a small notification stays).',
  ]),
  HelpArticle(Icons.backup_rounded, 'Backup aur restore', 'Backup and restore', [
    'Settings → Backup to file → Google Drive ya Files mein save karo.',
    'Naye phone pe pehli screen pe "Restore from backup", ya Settings → Restore from backup.',
    'Hafte mein ek baar backup lena achha hai.',
  ], [
    'Settings → Backup to file → save to Google Drive or Files.',
    'On a new phone, use "Restore from backup" on the first screen or in Settings.',
    'Take a backup about once a week.',
  ]),
];

/// How-to videos (YouTube). Leave url empty until a video is uploaded – the button stays hidden.
class HowToVideo {
  final String titleHi, titleEn, urlHi, urlEn;
  const HowToVideo(this.titleHi, this.titleEn, this.urlHi, this.urlEn);
}

const howToVideos = <HowToVideo>[
  HowToVideo('Poora app tour', 'Full app tour', '', ''),
  HowToVideo('Shuruaat: install aur setup', 'Getting started', '', ''),
  HowToVideo('Focus session aur strict mode', 'Focus sessions & strict mode', '', ''),
  HowToVideo('App blocking aur schedules', 'App blocking & schedules', '', ''),
  HowToVideo('Goals, roadmap aur smart planner', 'Goals, roadmap & smart planner', '', ''),
  HowToVideo('Kids mode aur parent dashboard', 'Kids mode & parent dashboard', '', ''),
];
