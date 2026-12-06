import '../../shared/models/models.dart';

/// Motivational thoughts in Hinglish and English. Most are original to FocusLock;
/// attributed ones are traditional / public-domain sayings.
enum ThoughtFor { all, kids, students, career, work, sleepy }

class Thought {
  final String hi;
  final String en;
  final String? by;
  final ThoughtFor audience;
  const Thought(this.hi, this.en, {this.by, this.audience = ThoughtFor.all});
}

const thoughts = <Thought>[
  // ---------- everyone
  Thought('Reels kal bhi milengi. Aaj ka waqt dobara nahi milega.', 'Reels will be there tomorrow. Today\'s time won\'t come back.'),
  Thought('Chhote kadam roz chalo, badi manzil apne aap paas aa jayegi.', 'Small steps every day bring big goals closer.'),
  Thought('Phone ko jeetne do, ya apne sapno ko. Dono saath nahi jeet sakte.', 'Either your phone wins or your dreams do. Not both.'),
  Thought('Focus ek muscle hai. Har session usse mazboot banata hai.', 'Focus is a muscle. Every session makes it stronger.'),
  Thought('Shuru karna sabse mushkil hai. Bas 2 minute shuru karo.', 'Starting is the hardest part. Just start for 2 minutes.'),
  Thought('Motivation aata-jaata hai. Aadat hi aage le jaati hai.', 'Motivation comes and goes. Habits carry you forward.'),
  Thought('Aaj ka 1 ghanta, kal ki badi jeet ki neev hai.', 'One hour today is the foundation of tomorrow\'s big win.'),
  Thought('Jo kaam aaj kar sakte ho, use kal pe mat chhodo.', 'Don\'t leave for tomorrow what you can do today.'),
  Thought('Kaal kare so aaj kar, aaj kare so ab.', 'Do tomorrow\'s work today, and today\'s work now.', by: 'Kabir'),
  Thought('Utho, jaago, aur tab tak mat ruko jab tak lakshya na mil jaye.', 'Arise, awake, and stop not till the goal is reached.', by: 'Swami Vivekananda'),
  Thought('Karm karo, phal ki chinta mat karo.', 'Do your work; don\'t worry about the result.', by: 'Bhagavad Gita'),
  Thought('Aise jiyo jaise kal aakhri din ho. Aise seekho jaise hamesha jeena ho.', 'Live as if you were to die tomorrow. Learn as if you were to live forever.', by: 'Mahatma Gandhi'),
  Thought('Shiksha sabse achha mitra hai.', 'Education is the best friend.', by: 'Chanakya'),
  Thought('Discipline matlab: jo zaroori hai woh karna, chahe man na kare.', 'Discipline is doing what matters even when you don\'t feel like it.'),
  Thought('Har "bas 5 minute scroll" 30 minute kha jaata hai.', 'Every "just 5 minutes of scrolling" eats 30.'),
  Thought('Tum apne phone se zyada smart ho. Use control karo.', 'You are smarter than your phone. Stay in control.'),
  // ---------- kids
  Thought('Pehle padhai, phir khel. Dono mein maza aayega!', 'Study first, then play. Both will be more fun!', audience: ThoughtFor.kids),
  Thought('Har homework ek chhota sa superpower hai.', 'Every homework is a tiny superpower.', audience: ThoughtFor.kids),
  Thought('Galti karna theek hai. Seekhna zaroori hai.', 'Mistakes are okay. Learning is what matters.', audience: ThoughtFor.kids),
  Thought('Aaj ek star aur kamao!', 'Earn one more star today!', audience: ThoughtFor.kids),
  Thought('Mehnat ka phal meetha hota hai.', 'Hard work brings sweet results.', audience: ThoughtFor.kids),
  Thought('Kitaab tumhari sabse achhi dost hai.', 'A book is your best friend.', audience: ThoughtFor.kids),
  // ---------- students / exams
  Thought('Exam se darr nahi, tayyari se jeet.', 'Don\'t fear the exam. Beat it with preparation.', audience: ThoughtFor.students),
  Thought('Roz ka 1 chapter, mahine ke 30 chapter.', 'One chapter a day is thirty a month.', audience: ThoughtFor.students),
  Thought('Revision woh hai jo marks banata hai.', 'Revision is what turns study into marks.', audience: ThoughtFor.students),
  Thought('Topper alag nahi hote, unki aadatein alag hoti hain.', 'Toppers aren\'t different. Their habits are.', audience: ThoughtFor.students),
  Thought('Aaj ka pasina, result ke din ki muskaan.', 'Today\'s sweat is result-day\'s smile.', audience: ThoughtFor.students),
  Thought('Doosron se compare mat karo. Kal ke khud se behtar bano.', 'Don\'t compare with others. Beat yesterday\'s you.', audience: ThoughtFor.students),
  // ---------- career / job seekers
  Thought('Har topic jo aaj padha, interview mein ek jawab ban jayega.', 'Every topic you learn today becomes an answer in the interview.', audience: ThoughtFor.career),
  Thought('Rejection ruk jaane ka signal nahi, behtar hone ka hai.', 'Rejection isn\'t a stop sign. It\'s a signal to improve.', audience: ThoughtFor.career),
  Thought('Offer letter ek din mein nahi aata. Roz ki tayyari se aata hai.', 'Offer letters aren\'t won in a day. They\'re won daily.', audience: ThoughtFor.career),
  Thought('Coding practice roz karo, confidence apne aap aayega.', 'Practise coding daily and confidence follows.', audience: ThoughtFor.career),
  Thought('Tumhara competition doosre nahi, tumhara distraction hai.', 'Your competition isn\'t others. It\'s your distraction.', audience: ThoughtFor.career),
  // ---------- work
  Thought('Busy rehna aur productive rehna alag hai.', 'Being busy and being productive are different things.', audience: ThoughtFor.work),
  Thought('Sabse mushkil kaam pehle. Baaki din aasaan.', 'Do the hardest task first. The rest of the day gets easier.', audience: ThoughtFor.work),
  Thought('90 minute ka deep work, din bhar ki meetings se zyada kaam karta hai.', '90 minutes of deep work beats a day of busywork.', audience: ThoughtFor.work),
  Thought('Notification ka jawab baad mein. Abhi focus.', 'Notifications can wait. Focus now.', audience: ThoughtFor.work),
  Thought('Seekhna band, badhna band.', 'Stop learning and you stop growing.', audience: ThoughtFor.work),
  // ---------- sleepy
  Thought('Neend aa rahi hai? Khade ho jao, paani piyo, 2 minute aur.', 'Sleepy? Stand up, drink water, two more minutes.', audience: ThoughtFor.sleepy),
  Thought('Thakaan aaram se jaati hai, scrolling se nahi.', 'Rest cures tiredness. Scrolling doesn\'t.', audience: ThoughtFor.sleepy),
  Thought('Achhi neend bhi padhai ka hissa hai. Time pe so jao.', 'Good sleep is part of studying. Sleep on time.', audience: ThoughtFor.sleepy),
];

ThoughtFor audienceFor(UserMode m) => switch (m) {
      UserMode.primary || UserMode.middle => ThoughtFor.kids,
      UserMode.career => ThoughtFor.career,
      UserMode.work => ThoughtFor.work,
    };

List<Thought> thoughtsFor(UserMode m) {
  final a = audienceFor(m);
  final list = thoughts.where((t) => t.audience == ThoughtFor.all || t.audience == a).toList();
  if (m == UserMode.career || m == UserMode.middle) {
    list.addAll(thoughts.where((t) => t.audience == ThoughtFor.students));
  }
  return list;
}

/// Same thought all day, a new one tomorrow.
Thought thoughtOfTheDay(UserMode m, DateTime now) {
  final list = thoughtsFor(m);
  final day = DateTime(now.year, now.month, now.day).difference(DateTime(2024)).inDays;
  return list[day % list.length];
}
