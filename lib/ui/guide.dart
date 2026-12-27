import 'strings.dart';

/// One chapter of the user guide.
typedef Chapter = ({
  String title,
  List<String> steps,
  List<String> text,

  /// What each control does.
  List<(String control, String action)> controls,
});

List<Chapter> get guide => isItalian ? _it : _en;

const _accents = {'à': 'a', 'è': 'e', 'é': 'e', 'ì': 'i', 'ò': 'o', 'ù': 'u'};

String _plain(String text) =>
    text.toLowerCase().replaceAllMapped(RegExp('[àèéìòù]'), (match) {
      return _accents[match[0]]!;
    });

/// The chapters that have all the words of [query], each with only the parts that answer.
/// A chapter whose title answers comes first, and whole.
List<Chapter> searchGuide(String query) {
  final words = _plain(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return guide;
  bool answers(String text) {
    final plain = _plain(text);
    return words.every(plain.contains);
  }

  final byTitle = <Chapter>[];
  final byContent = <Chapter>[];
  for (final chapter in guide) {
    if (answers(chapter.title)) {
      byTitle.add(chapter);
      continue;
    }
    // Steps only make sense together.
    final part = (
      title: chapter.title,
      steps: chapter.steps.any(answers) ? chapter.steps : const <String>[],
      text: chapter.text.where(answers).toList(),
      controls: [
        for (final (control, action) in chapter.controls)
          if (answers('$control $action')) (control, action),
      ],
    );
    if (part.steps.isNotEmpty ||
        part.text.isNotEmpty ||
        part.controls.isNotEmpty) {
      byContent.add(part);
    }
  }
  return [...byTitle, ...byContent];
}

// Texts are written in full in both languages.
// ignore_for_file: lines_longer_than_80_chars
const _en = <Chapter>[
  (
    title: 'Connect the BeatBox and hear it',
    steps: [
      'Connect the USB cable to the phone, tablet or computer. A phone needs a USB-C cable or an adapter that also carries data.',
      'Turn the knob on the back of the BeatBox to switch it on. The USB symbol at the top turns green.',
      'If the sound does not come from the box, open Settings and choose the USB output in Play through. The app remembers it.',
    ],
    text: [
      'The box is two devices in one: the buttons send commands, and the speakers are a USB sound card. The computer does not switch to those speakers by itself.',
    ],
    controls: [],
  ),
  (
    title: 'The words of the app',
    steps: [],
    text: [
      'Everything is built from small pieces that fit into bigger ones. Once these words are clear, every page makes sense.',
    ],
    controls: [
      (
        'Sound',
        'A recording: a drum hit, a note, your voice. Some are included and you can add your own.',
      ),
      (
        'Pad',
        'One of the 16 rubber buttons. It holds one sound and remembers how to play it: volume, pitch, start, end, choke.',
      ),
      (
        'Group',
        'A set of 16 pads. There are four, A, B, C and D, so 64 sounds in all. At first A has drums, B bass and plucked notes, C chords, D effects.',
      ),
      (
        'Beat and bar',
        'The beat is where you would tap your foot. Four beats make a bar.',
      ),
      (
        'Step',
        'A small square of the grid. With the 1/16 grid a bar has 16 steps, four for each beat.',
      ),
      (
        'Pattern',
        'The notes of one group, from 1 to 32 bars long, that go round and round. Each group has 16 of them.',
      ),
      (
        'Loop',
        'What you hear when the patterns of the four groups go round together.',
      ),
      (
        'Scene',
        'A choice of one pattern for each group, for a number of bars. For example the verse.',
      ),
      ('Song', 'A row of scenes, from the first to the last.'),
      (
        'Project',
        'All of this together: sounds on the pads, patterns, song, volumes, effects and tempo.',
      ),
    ],
  ),
  (
    title: 'Play and Rec: what changes',
    steps: [
      'Press Play: the loop goes round. Hit the pads as much as you like, nothing is written.',
      'When you like what you are playing, press Rec without stopping the music. The button turns red and from now on every hit is written into the grid.',
      'Press Rec again: writing stops, the music goes on and you hear what you wrote.',
      'Press Stop when you have finished. Rec switches off too.',
    ],
    text: [
      'Play is for listening and practising. Rec is for writing. This is the same on every page and on the BeatBox.',
      'You can also press Rec when everything is stopped: the music starts and writes from the first moment. With Count-in on, you first hear a bar of clicks to get ready.',
      'Writing adds to what is there, it does not replace it. So you can record the kick on the first round, the snare on the second and the hats on the third.',
      'Tapping a square of the grid always writes or removes a note, with the music playing or stopped. Rec is not needed for that.',
    ],
    controls: [
      (
        'Play, stop',
        'On the Sequencer page cc1 and cc2. On the other pages cc5. On a keyboard, the space bar',
      ),
      ('Rec', 'On the Sequencer page cc3. On the other pages Shift + cc5'),
    ],
  ),
  (
    title: 'Your first loop, step by step',
    steps: [
      'Open Sequencer, choose Group A and an empty pattern: the ones with a dot already have notes. Leave Length at 1 bar and Grid at 1/16.',
      'Kick: on the Kick row tap steps 1 and 9. Press Play and listen.',
      'Snare: on the Snare row tap steps 5 and 13. It is already a beat.',
      'Hats: press Rec and hit pad 15 regularly, twice for each click. Each hit moves to the closest step by itself.',
      'Bass: choose Group B and, with Rec still on, play a few of the bottom pads. Start with a single note together with the kick.',
      'Chords: choose Group C and play one chord at the start of the bar.',
      'Press Rec to stop writing, and play over your loop.',
    ],
    text: [
      'Made a mistake? Undo takes back everything you played in the last time round the loop, and Redo gives it back. Tap a step to remove just that one.',
      'The included bass, plucked notes and chords are all in C minor, so they sound good together whichever you press.',
      'To try a variation without losing this one, choose another pattern and write there.',
    ],
    controls: [],
  ),
  (
    title: 'Grid, swing and patterns',
    steps: [],
    text: [
      'Grid decides where your hits land. It changes only what you write from now on: the notes that are there stay where they are.',
      'Choose another pattern while it plays and its number stays yellow until its turn comes, at the next bar or at the end of the loop, as you prefer.',
      'With patterns longer than one bar the grid turns its pages along with the music. Moving to another bar by hand stops that; Follow the music starts it again.',
      'If you make a pattern shorter, the notes that no longer fit are kept. Make it longer again and they come back.',
    ],
    controls: [
      ('1/8', '8 steps in a bar. Simple rhythms'),
      ('1/16', '16 steps in a bar. The usual choice for most beats'),
      ('1/32', '32 steps in a bar. Fast rolls'),
      (
        'Triplets',
        'Three equal notes where there would be two. A rolling feel, as in shuffle, or fast hats',
      ),
      (
        'Free',
        'No correction: hits stay exactly where you played them, with your own small delays',
      ),
      (
        'Swing',
        'Delays every second sixteenth. At 50% it is perfectly even, towards 66% it bounces. It works while playing, so you can change it at any time without spoiling the notes',
      ),
      (
        'Pads write steps',
        'The 16 pads become the 16 steps of the selected sound. Handy for writing without playing in time',
      ),
    ],
  ),

  (
    title: 'Tap the tempo, Click and Count-in',
    steps: [],
    text: [
      'Three buttons at the top that help you play in time. The click is only heard: it never ends up in the pattern, in a sound or in a file.',
    ],
    controls: [
      (
        'Tap the tempo',
        'Sets the speed without knowing the number. Listen to the song in your head and press the button on each beat, at least four times: the BPM follow you. From the BeatBox: Shift + cc1 on Sequencer',
      ),
      (
        'BPM',
        'The beats in a minute: 90 is calm, 120 a dance step, 170 very fast. Tap the number to type it',
      ),
      ('Click: off', 'No click. You keep time with your own drums'),
      (
        'Click: with Rec',
        'The click sounds only while Rec is on. It is the most useful choice',
      ),
      (
        'Click: always',
        'It sounds whenever the music plays. Good for practising',
      ),
      (
        'Count-in',
        'If you press Rec with the music stopped, you first hear a bar of clicks, 1 2 3 4, and then it starts writing. It gives you time to move your hands to the pads. With the music already playing it does nothing',
      ),
    ],
  ),
  (
    title: 'Strength and levels',
    steps: [],
    text: [],
    controls: [
      (
        'Soft, Normal, Loud',
        'How hard the next notes are, played or clicked. The grid shows them in three colours',
      ),
      (
        '16 levels, above the pads',
        'All the pads play the selected sound, from soft at the bottom left to loud at the top right',
      ),
    ],
  ),
  (
    title: 'How a pad answers',
    steps: [],
    text: [
      'Open Play and select a pad by playing it, or with Shift + pad to select it in silence. These settings belong to that pad only, and are saved with the project.',
      'A pad never plays over itself: hitting it again cuts the previous hit and starts over. To cut other pads too, use Choke, explained in the next chapter.',
    ],
    controls: [
      (
        'Plays to the end',
        'One tap is enough and the sound plays whole. Right for drums',
      ),
      (
        'Plays while held',
        'The sound stops when you let go. Right for notes, voices and long sounds',
      ),
      (
        'Loop',
        'The sound starts again by itself when it ends. Hit the pad again to stop it. With Plays while held it lasts as long as you hold it',
      ),
      (
        'Note repeat',
        'While you hold a pad it repeats in time, at the speed you choose. Right for fast hats and rolls',
      ),
      (
        '16 levels',
        'The selected sound goes on all the pads, from soft to loud. The pads of the BeatBox do not feel how hard you hit, so this is the way to play with dynamics',
      ),
    ],
  ),
  (
    title: 'Choke: one sound stops another',
    steps: [
      'Open Play and select pad 15 of Group A, the closed hat. Set Choke to 1.',
      'Select pad 16, the open hat, and set Choke to 1 there too.',
      'Hit 16 and right after 15: the open hat stops at once.',
      'To hear it even better, do the same with two chords of Group C. Without choke they pile up, with choke each one takes the place of the one before.',
    ],
    text: [
      'Think of the hi-hat of a drum kit: two cymbals that ring when open. When the drummer closes them with the foot, the ringing stops. They cannot ring open and be closed at the same time. Choke does this for pads.',
      'The number is the name of a family. Pads with the same number stop each other: when one starts, any other of its family that is still sounding goes quiet. There are four families, from 1 to 4. Off means that the pad stops nobody and nobody stops it.',
      'The number is not a strength: 4 does not cut more than 1. You need different numbers only to have separate families, for example 1 for the hats and 2 for the bass.',
      'It works between groups as well: a pad of Group A and one of Group B, both with 1, stop each other. It works the same when you play and when the pattern plays.',
      'Do not write two pads of the same family on the same step: only one of them would be heard.',
    ],
    controls: [
      ('Open and closed hat', 'The classic use. It makes the drums sound real'),
      (
        'Bass',
        'Give all its notes the same number: they never overlap, and the low end stays clean',
      ),
      (
        'Chords and long samples',
        'The new one replaces the old one, with no muddle',
      ),
      (
        'Slices of one song',
        'When you cut a song over the pads, a new slice stops the one before, as if you were moving the needle on a record',
      ),
      (
        'A silent stop',
        'A pad in Loop goes quiet when another pad of its family is hit',
      ),
      (
        'From the BeatBox',
        'A short tap on cc7, on every page except Sequencer: Off, 1, 2, 3, 4 and Off again, for the selected pad',
      ),
    ],
  ),
  (
    title: 'Mixer: balance the groups',
    steps: [
      'Turn everything down a little, then bring up the drums until they feel right.',
      'Add the bass: loud enough to feel it, without covering the kick.',
      'Add chords and effects last, quieter than you would think.',
      'Watch the level at the top: if it turns red the sound may be harsh. Lower Master or the groups.',
    ],
    text: [
      'A project sounds better when each part has its own place. Volume decides what is in front, Pan decides what is on the left and on the right.',
    ],
    controls: [
      (
        'Volume',
        'How loud the whole group is. The volume of a single pad is on the knobs, on the Sound page',
      ),
      (
        'Pan',
        'Left or right. Keep kick and bass in the middle and move the rest slightly',
      ),
      (
        'Mute',
        'Silences the group while its pattern goes on. Bringing the drums back after a bar without them is a trick that always works. From the BeatBox: Shift + cc1 to cc4',
      ),
      (
        'Effect 1 and 2',
        'Two effects for that group only, one after the other',
      ),
      (
        'Master',
        'Volume and effects on everything together. Its two effects are also the ones the joystick bends',
      ),
    ],
  ),
  (
    title: 'The effects, one by one',
    steps: [],
    text: [
      'Each effect has a single control, Amount. On compares the sound with and without it. Start low: an effect works best when you miss it as soon as it is off.',
    ],
    controls: [
      (
        'Filter',
        'In the middle it does nothing. Lower, it removes the high sounds and all becomes dark, as if heard from the next room. Higher, it removes the bass and all becomes thin',
      ),
      (
        'Reverb',
        'The echo of a room, from a small one to a hall. Good on snare, claps and chords, rarely on the bass',
      ),
      (
        'Delay',
        'Repeats the sound in time with the tempo, more and more times. Good on short notes and voices',
      ),
      (
        'Overdrive',
        'Pushes the sound until it distorts, like an amplifier turned up. It gives body to bass and drums',
      ),
      (
        'Bit crusher',
        'Makes the sound rough and digital, like an old video game',
      ),
      (
        'Lo-fi tape',
        'A worn cassette: fewer highs, less bass and a pitch that wavers slightly',
      ),
      (
        'Isolator',
        'In the middle it does nothing. Lower, it removes the highs. Higher, it removes the bass. Unlike the filter, it leaves the middle in place, as on a DJ mixer',
      ),
      (
        'Compressor',
        'Brings loud and soft closer together. The sound becomes denser and seems louder',
      ),
    ],
  ),

  (
    title: 'Live effects',
    steps: [],
    text: [
      'Hold cc7 on any page and press one of the first eight pads: everything changes until you let the pad go. Once the pad is down you can let go of cc7 and keep playing. Move the joystick to make the effect weaker or stronger.',
      'On the screen, choose Live effects above the pads. They are not written into the pattern, but Record to file and Record the loop do hear them.',
    ],
    controls: [
      ('Pads 1 and 2', 'Muffled, thin'),
      ('Pads 3, 4 and 5', 'Repeat the last quarter, eighth or sixteenth'),
      ('Pad 6', 'Chop the sound in sixteenths'),
      ('Pad 7', 'Echo, which fades by itself after you let go'),
      ('Pad 8', 'Crush: rough, like an old game'),
    ],
  ),

  (
    title: 'BeatBox controls: all pages except Sequencer',
    steps: [],
    text: [],
    controls: [
      ('16 pads', 'Play the sounds of the group'),
      ('Shift + pad', 'Select a pad without playing it'),
      ('cc1 to cc4', 'Group A, B, C, D'),
      ('cc5', 'Play or stop. On the Song page it plays the song'),
      ('cc6', 'Loop the selected pad. Hit the pad again to stop it'),
      ('Hold cc6 + pad, on Sample', 'Record onto that pad while you hold it'),
      ('Hold cc7 + pad 1 to 8', 'Live effects'),
      (
        'cc7',
        'A short tap. Choke: pads with the same number cut each other off',
      ),
      ('Shift + cc1 to cc4', 'Mute a group'),
      ('Shift + cc5', 'Rec: writes in the pattern'),
      ('Shift + cc6', 'Note repeat: a held pad repeats in time'),
      ('Shift + cc7', 'Metronome: off, while recording, always'),
    ],
  ),

  (
    title: 'BeatBox controls: Sequencer page',
    steps: [],
    text: [
      'Pad numbers are the ones printed on the box: 1 is at the top left.',
    ],
    controls: [
      ('cc1, cc2, cc3', 'Play, stop, Rec'),
      ('Hold cc4 + pad 1 to 6', 'Length: 1, 2, 4, 8, 16 or 32 bars'),
      ('Hold cc5 + pad', 'Pattern 1 to 16'),
      ('Hold cc6 + pad 1 to 4', 'Group A, B, C, D'),
      ('Hold cc7 + pad 1 to 8', 'Live effects'),
      (
        'cc7',
        'A short tap. Step mode: the 16 pads are the 16 steps of the selected sound',
      ),
      ('Shift + cc1', 'Tap the tempo'),
      ('Shift + cc2', 'Redo'),
      ('Shift + cc3', 'Rec'),
      ('Shift + cc4, cc5, cc6', 'Soft, normal, loud'),
      ('Shift + cc7', 'Undo'),
    ],
  ),

  (
    title: 'Joystick',
    steps: [],
    text: [
      'The joystick has two jobs, Navigate and Effects. The screen always shows which one is on and what each direction does. To switch, hold the joystick down for half a second.',
      'Navigate moves around the page, one step per push, and keeps going while you hold it.',
    ],
    controls: [
      ('Shift + left or right', 'Previous or next page, always'),
      ('Play', 'Move over the pads. Press to listen'),
      ('Sequence', 'Left and right change bar, up and down change sound'),
      ('Song', 'Choose a scene. Press to play from there'),
      (
        'Sample',
        'Up and down go through the sounds and play them. Press to put one on the pad',
      ),
      (
        'Mixer',
        'Left and right choose the group, up and down its volume. Press to mute',
      ),
      ('Projects', 'Up and down choose a project. Press to open it'),
      (
        'Effects, on every page',
        'Left and right bend the first master effect, up and down the second. Let go and the sound comes back',
      ),
      (
        'Effects, press',
        'Lock the sound where it is. You can switch to Navigate and keep it; press again in Effects to free it',
      ),
    ],
  ),

  (
    title: 'Knobs',
    steps: [],
    text: [
      'Hold Shift and press a knob to change what all four do: the first opens Volumes, the second Effects, the third Sound, the fourth Envelope.',
    ],
    controls: [
      ('Volumes', 'The four groups. With Shift, left and right balance'),
      (
        'Shift, on Sequence',
        'Tempo, swing, master volume and balance of the group',
      ),
      (
        'Effects',
        'Two effects of the group and two on everything. Press a knob to switch one off',
      ),
      ('Sound', 'Volume, pitch, start and end of the selected pad'),
      ('Envelope', 'Attack, decay, sustain and release of the selected pad'),
      ('Press a knob', 'Back to the starting value'),
    ],
  ),

  (
    title: 'Sample your own sounds',
    steps: [
      'Open Sample and select a pad with Shift + pad, or by playing it.',
      'Press Record from microphone, make the sound and stop. Or press Import audio and choose one or more files: they go on that pad and the ones after it.',
      'Drag the edges of the waveform to keep only the part you want. To be precise, pinch with two fingers or press Zoom in; Look at the start and Look at the end take you to the edges.',
      'To spread a long sound over the pads, choose how to slice it and press Put slices on this group.',
      'Shape it with the envelope: attack fades in, decay falls to the sustain level, release fades out when a held pad is let go.',
    ],
    text: [
      'The BeatBox also has an audio input, which the computer sees as a device apart from its speakers, with a similar name. To use it, choose the USB one in Input, on the Sample page. Speakers and input are chosen separately, so you can listen from the BeatBox and record from the phone, or the other way round.',
      'From the box: hold cc6, then hold a pad. It records until you let the pad go. You can also have it wait for a sound, or stop by itself after some bars.',
      'After the first recording the input stays open, so the next one starts at once. The page always says so, and the input closes when you leave it. While it is open, Recover the last 25 seconds saves what you played without recording.',
      'By playing is the fourth way to slice: press Get ready, start the sound with a pad, and press a new pad wherever you want a cut.',
      'Release is heard on pads set to "Plays while held", on the Play page.',
      'If your sounds are in a zip file, open it first and then choose the files inside.',
      'Save the group as a kit to use the same sounds in other projects.',
    ],
    controls: [],
  ),
  (
    title: 'Slice a sound over the pads',
    steps: [
      'Put a long sound on a pad: a few bars of drums, a phrase, a piece of music.',
      'Move the red edges so that it starts exactly on the first hit.',
      'Choose one of the four ways below. The lines on the waveform show where it will be cut.',
      'Press Put the slices on this group. The first slice goes on pad 1, at the top left, then in the order of the printed numbers.',
      'Play the slices in a new order. Give them the same Choke so that they do not overlap.',
    ],
    text: [
      'The original sound is not touched: each pad only remembers where to start and where to stop. The slices replace the sounds of the group, and Undo brings them back.',
    ],
    controls: [
      (
        'Equal parts',
        '2, 4, 8 or 16 slices of the same length. For a loop that is already in time',
      ),
      (
        'By attacks',
        'Cuts where a new hit starts. If it finds too many or too few, move Sensitivity. For drums and plucked notes',
      ),
      (
        'By hand',
        'Tap where you want the cut, tap a cut to remove it. For voices and difficult points; zoom in first',
      ),
      (
        'By playing',
        'Press Get ready, start the sound with a pad and press a new pad wherever you want a cut. For cutting by ear',
      ),
    ],
  ),
  (
    title: 'Envelope: the shape of a sound',
    steps: [
      'On the Sample page choose a pad and press one of the ready-made shapes under Start from. Play the pad and listen.',
      'Drag the three points of the drawing: the first is the attack, the second decay and sustain together, the third the release.',
      'Open Filter or Pitch to make those move at every hit too.',
    ],
    text: [
      'The envelope says how a sound moves from when you press the pad to when it goes quiet. It can move three things: the volume, a filter and the pitch.',
      'Short times have most of the room on the controls, because there a few milliseconds change everything. A second has 1000 milliseconds (ms).',
      'Undo takes everything back, and As recorded puts the pad back as it was at the beginning, except for volume, edges and pitch.',
    ],
    controls: [
      (
        'Attack',
        'How long it takes to reach full volume. At 0 it starts at once, higher it fades in',
      ),
      (
        'Hold',
        'How long it stays at full volume before going down. A few milliseconds make drums fuller',
      ),
      ('Decay', 'How long it takes to go down to the sustain'),
      (
        'Sustain',
        'The volume at which it stays afterwards. It is a level, not a time. At 100% there is no drop, at 0 the sound ends with the decay',
      ),
      (
        'Release',
        'How long it takes to fade when you let go. You hear it only with Plays while held',
      ),
      (
        'Curve',
        'At 0 the volume moves in a straight line. Higher, it moves fast at first and slowly at the end, as real instruments do',
      ),
      (
        'Filter: frequency and resonance',
        'Where the filter cuts, and how much it stresses that point. High resonance makes it whistle',
      ),
      (
        'Filter: movement',
        'How far the envelope moves the frequency. Above 0 it opens and closes again, below 0 the opposite. This gives the “wah” of synthesizers',
      ),
      (
        'Pitch',
        'The sound starts higher or lower and slides to its note. 12 to 24 semitones in 50 ms give a kick more punch; from below, it sounds like a voice sliding up',
      ),
      (
        'Ready-made shapes',
        'Short for tight drums and bass, Punch for kick and snare, Soft for chords, Swell for sounds that fade in, Plucked for a filter that closes',
      ),
    ],
  ),
  (
    title: 'Kits: use your sounds again',
    steps: [],
    text: [
      'A kit keeps the 16 sounds of a group and how each pad plays them: volume, pitch, edges, envelope, choke. It does not keep patterns, or the volume and effects of the group.',
      'On the Sample page, save the group as a kit and give it a name. In any project, choose the group and press Load.',
      'Loading a kit changes the sounds but not the notes: a good way to hear the same rhythm with other drums. Undo brings the old sounds back.',
    ],
    controls: [],
  ),

  (
    title: 'Turn the loop into a sound',
    steps: [
      'On Sequencer, under the grid, choose Everything or one group and press Record the loop.',
      'It plays twice: the first time fills the echoes, the second is recorded at the exact length.',
      'Press the pad that should play it, in any group.',
    ],
    text: [
      'The effects are already inside the sound, so you can switch them off and start again from there.',
    ],
    controls: [],
  ),
  (
    title: 'Four ways to record, and when to use them',
    steps: [],
    text: [
      'The app can record four different things. If you do not find what you recorded, you probably wanted one of the others.',
    ],
    controls: [
      (
        'Rec',
        'At the top. Writes in the pattern which pads you hit and when. It does not record audio: you can still change the sounds and the tempo',
      ),
      (
        'Record from microphone',
        'On the Sample page. Records a real sound and puts it on a pad',
      ),
      (
        'Record the loop',
        'On the Sequencer page. Turns what is playing into a sound and puts it on a pad, effects included',
      ),
      (
        'Record to file',
        'At the top. Records everything you hear until you stop it, and saves a WAV file to share or to use elsewhere',
      ),
    ],
  ),

  (
    title: 'Play melodies in a scale',
    steps: [],
    text: [
      'On Play, switch on Melodic: the selected sound goes across all 16 pads, each with its note. The names count the original sound as a C.',
      'Choose a scale to hide the notes that do not belong to it. The pattern remembers pads, not notes: changing the scale also changes what you have already written in that group.',
    ],
    controls: [],
  ),

  (
    title: 'Build a whole song',
    steps: [
      'Make a few patterns in Sequencer, for example 1 for the verse and 2 for the chorus.',
      'Open Song and press Add a scene: it takes the patterns that are active now.',
      'Change the patterns and the number of bars of each scene, then duplicate and move scenes.',
      'Press Play. To save the result as a WAV file, press Record to file first.',
    ],
    text: [],
    controls: [],
  ),
  (
    title: 'What Undo takes back',
    steps: [],
    text: [
      'Undo and Redo remember the last 100 changes to the open project, one at a time. Opening another project starts from scratch.',
    ],
    controls: [
      (
        'It takes back',
        'Notes, cleared patterns, sounds on the pads, pad settings, slices, loaded kits, scales and scenes',
      ),
      (
        'It does not touch',
        'Volume and effects of the groups and of the master, tempo and swing. They are played by hand, and going back would change them while you play',
      ),
      (
        'Deleted sounds, kits and projects',
        'They do not come back. This is why the app asks for confirmation first',
      ),
    ],
  ),

  (
    title: 'Save and share',
    steps: [],
    text: [
      'Projects save themselves on this device. Removing the app also removes them, so save a backup now and then.',
      'On the Projects page, Share project makes one file with the project and its own sounds inside. Anyone can open it with Open a file.',
    ],
    controls: [],
  ),

  (
    title: 'Move to another device',
    steps: [
      'On the old device open Projects and press Save everything. You get one ZIP file.',
      'Copy the file to the new device, for example with a USB stick or a cloud drive.',
      'On the new one open Open BeatBox, then Projects, and press Open a file. Do not unzip it.',
      'Connect the BeatBox and choose its speakers on the Settings page: they depend on the device.',
    ],
    text: [
      'The file holds all the projects with their patterns, scenes and effects, the sounds you recorded or imported, your kits and your settings.',
      'Restoring never deletes. If a project is different on the two devices you keep both, and the one from the backup has the date in its name.',
      'The sounds inside are normal WAV files, so other programs can use them too.',
    ],
    controls: [],
  ),
  (
    title: 'Settings, explained',
    steps: [],
    text: [],
    controls: [
      (
        'Language',
        'Italian, English or the one of the device. It changes at once',
      ),
      (
        'Play through',
        'Where the sound comes from. Choose the USB output to hear it from the BeatBox',
      ),
      (
        'Buffer',
        'How much sound is prepared in advance. Small answers sooner but may crackle, big is safer but slower. Try 64 or 128, and go up if you hear crackles',
      ),
      (
        'From the hit to the speakers',
        'The time measured by the app, in thousandths of a second. Under 30 you hardly notice it',
      ),
      (
        'Correction',
        'If your notes land early or late, play in time with the click eight times. It moves only where hits are written, not how soon you hear them',
      ),
      ('Reverse', 'If the joystick goes the wrong way on one of its axes'),
      (
        'Messages received',
        'What the BeatBox is sending. It helps to understand whether a control works',
      ),
    ],
  ),

  (
    title: 'Without the BeatBox',
    steps: [],
    text: [],
    controls: [
      (
        '1 2 3 4, Q W E R, A S D F, Z X C V',
        'The 16 pads, in the same position',
      ),
      ('Space', 'Play and stop'),
      ('Backspace, or Ctrl or Cmd + Z', 'Undo. With Shift, redo'),
      ('Double tap on a knob', 'Same as pressing it'),
    ],
  ),

  (
    title: 'If something does not work',
    steps: [],
    text: [],
    controls: [
      (
        'The pads play nothing and an orange light is on',
        'The box is in Mode 2. Hold Shift and press the joystick to go back to Mode 1.',
      ),
      (
        'The joystick goes the wrong way',
        'Open the Settings page and reverse left and right or up and down.',
      ),
      (
        'Everything sounds muffled or full of echo',
        'The joystick may have locked an effect. Choose Effects above the joystick on screen and press the red padlock.',
      ),
      (
        'The BeatBox is not found',
        'Check that it is switched on and that the cable carries data. Close other music programs.',
      ),
      (
        'Sound comes from the phone or computer',
        'Choose the speakers on the Settings page. If they are not in the list, switch the box off and on.',
      ),
      (
        'Sound arrives late',
        'Bluetooth speakers and headphones always add a delay. Use a cable or the speakers of the box.',
      ),
      (
        'My hits land early or late',
        'On the Settings page press Play in time with the click and hit a pad with the clicks, eight times. The app measures the delay and corrects it.',
      ),
      (
        'A click plays while recording',
        'It is the metronome. Switch it off at the top.',
      ),
    ],
  ),
];

const _it = <Chapter>[
  (
    title: 'Collega il BeatBox e sentilo suonare',
    steps: [
      'Collega il cavo USB al telefono, al tablet o al computer. Al telefono serve un cavo USB-C o un adattatore che trasmetta anche i dati.',
      'Gira la manopola sul retro del BeatBox per accenderlo. Il simbolo USB in alto diventa verde.',
      'Se il suono non esce dal BeatBox, apri Impostazioni e scegli l\'uscita USB in Suona attraverso. L\'app se la ricorda.',
    ],
    text: [
      'Il BeatBox è due dispositivi in uno: i tasti mandano comandi e le casse sono una scheda audio USB. Il computer non passa da solo a quelle casse.',
    ],
    controls: [],
  ),
  (
    title: 'Le parole dell\'app',
    steps: [],
    text: [
      'Tutto è fatto di pezzi piccoli che stanno dentro pezzi più grandi. Quando queste parole sono chiare, ogni pagina si capisce da sola.',
    ],
    controls: [
      (
        'Suono',
        'Una registrazione: un colpo di batteria, una nota, la tua voce. Alcuni sono inclusi e puoi aggiungere i tuoi.',
      ),
      (
        'Pad',
        'Uno dei 16 tasti di gomma. Tiene un suono e ricorda come suonarlo: volume, intonazione, inizio, fine, choke.',
      ),
      (
        'Gruppo',
        'Un insieme di 16 pad. Sono quattro, A, B, C e D, quindi 64 suoni in tutto. All\'inizio A ha la batteria, B basso e note pizzicate, C accordi, D effetti.',
      ),
      (
        'Tempo e battuta',
        'Il tempo è dove batteresti il piede. Quattro tempi fanno una battuta.',
      ),
      (
        'Passo',
        'Un quadratino della griglia. Con la griglia da 1/16 una battuta ha 16 passi, quattro per ogni tempo.',
      ),
      (
        'Pattern',
        'Le note di un gruppo, lunghe da 1 a 32 battute, che girano in tondo. Ogni gruppo ne ha 16.',
      ),
      (
        'Loop',
        'Quello che senti quando i pattern dei quattro gruppi girano insieme.',
      ),
      (
        'Scena',
        'La scelta di un pattern per ogni gruppo, per un certo numero di battute. Per esempio la strofa.',
      ),
      ('Brano', 'Una fila di scene, dalla prima all\'ultima.'),
      (
        'Progetto',
        'Tutto questo insieme: suoni sui pad, pattern, brano, volumi, effetti e tempo.',
      ),
    ],
  ),
  (
    title: 'Avvia e Rec: che cosa cambia',
    steps: [
      'Premi Avvia: il loop gira. Colpisci i pad quanto vuoi, non viene scritto nulla.',
      'Quando quello che suoni ti piace, premi Rec senza fermare la musica. Il tasto diventa rosso e da quel momento ogni colpo viene scritto nella griglia.',
      'Premi di nuovo Rec: smette di scrivere, la musica continua e senti quello che hai scritto.',
      'Premi Ferma quando hai finito. Si spegne anche Rec.',
    ],
    text: [
      'Avvia serve per ascoltare e provare. Rec serve per scrivere. Vale in tutte le pagine e anche sul BeatBox.',
      'Puoi premere Rec anche a musica ferma: la musica parte e scrive dal primo istante. Con Conteggio attivo senti prima una battuta di click per prepararti.',
      'Scrivere aggiunge a quello che c\'è, non lo sostituisce. Quindi puoi registrare la cassa al primo giro, il rullante al secondo e i charleston al terzo.',
      'Toccare un quadratino della griglia scrive o toglie sempre una nota, a musica ferma o in moto. Per quello Rec non serve.',
    ],
    controls: [
      (
        'Avvia, ferma',
        'In Sequencer cc1 e cc2. Nelle altre pagine cc5. Da tastiera, la barra spaziatrice',
      ),
      ('Rec', 'In Sequencer cc3. Nelle altre pagine Shift + cc5'),
    ],
  ),
  (
    title: 'Il tuo primo loop, passo per passo',
    steps: [
      'Apri Sequencer, scegli Gruppo A e un pattern vuoto: quelli con il pallino hanno già delle note. Lascia Durata a 1 battuta e Griglia a 1/16.',
      'Cassa: nella riga Kick tocca i passi 1 e 9. Premi Avvia e ascolta.',
      'Rullante: nella riga Snare tocca i passi 5 e 13. È già un ritmo.',
      'Charleston: premi Rec e colpisci il pad 15 in modo regolare, due volte per ogni click. Ogni colpo va da solo sul passo più vicino.',
      'Basso: scegli Gruppo B e, con Rec ancora acceso, suona qualche pad in basso. Comincia con una sola nota insieme alla cassa.',
      'Accordi: scegli Gruppo C e suona un accordo all\'inizio della battuta.',
      'Premi Rec per smettere di scrivere, e suona sopra il tuo loop.',
    ],
    text: [
      'Hai sbagliato? Annulla toglie tutto quello che hai suonato nell\'ultimo giro del loop, e Ripristina lo rimette. Tocca un passo per togliere solo quello.',
      'Basso, note pizzicate e accordi inclusi sono tutti in Do minore, quindi stanno bene insieme qualunque cosa premi.',
      'Per provare una variazione senza perdere questa, scegli un altro pattern e scrivi lì.',
    ],
    controls: [],
  ),
  (
    title: 'Griglia, swing e pattern',
    steps: [],
    text: [
      'Griglia decide dove vanno i tuoi colpi. Cambia solo quello che scrivi da adesso: le note che ci sono restano dove sono.',
      'Se scegli un altro pattern mentre suona, il suo numero resta in giallo finché non arriva il suo turno, alla prossima battuta o alla fine del loop, come preferisci.',
      'Con i pattern più lunghi di una battuta la griglia gira pagina insieme alla musica. Se ti sposti a mano su un\'altra battuta si ferma lì; Segui la musica la fa ripartire.',
      'Se accorci un pattern, le note che non ci stanno più vengono conservate. Se lo allunghi di nuovo, tornano.',
    ],
    controls: [
      ('1/8', '8 passi per battuta. Ritmi semplici'),
      (
        '1/16',
        '16 passi per battuta. La scelta normale per quasi tutti i ritmi',
      ),
      ('1/32', '32 passi per battuta. Rullate veloci'),
      (
        'Terzine',
        'Tre note uguali dove ce ne starebbero due. Un andamento che rotola, come nello shuffle, o charleston veloci',
      ),
      (
        'Libera',
        'Nessuna correzione: i colpi restano esattamente dove li hai suonati, con i tuoi piccoli ritardi',
      ),
      (
        'Swing',
        'Ritarda un sedicesimo sì e uno no. Al 50% è perfettamente regolare, verso il 66% rimbalza. Agisce mentre suona, quindi puoi cambiarlo quando vuoi senza rovinare le note',
      ),
      (
        'I pad scrivono i passi',
        'I 16 pad diventano i 16 passi del suono selezionato. Comodo per scrivere senza suonare a tempo',
      ),
    ],
  ),

  (
    title: 'Batti il tempo, Click e Conteggio',
    steps: [],
    text: [
      'Tre tasti in alto che aiutano a suonare a tempo. Il click si sente e basta: non finisce mai nel pattern, in un suono o in un file.',
    ],
    controls: [
      (
        'Batti il tempo',
        'Imposta la velocità senza sapere il numero. Pensa alla canzone che hai in testa e premi il tasto a ogni tempo, almeno quattro volte: i BPM ti seguono. Dal BeatBox: Shift + cc1 in Sequencer',
      ),
      (
        'BPM',
        'I battiti in un minuto: 90 è tranquillo, 120 è da ballare, 170 è velocissimo. Tocca il numero per scriverlo',
      ),
      ('Click: spento', 'Nessun click. Il tempo lo tieni con la tua batteria'),
      (
        'Click: solo con Rec',
        'Il click suona solo mentre Rec è acceso. È la scelta più utile',
      ),
      (
        'Click: sempre',
        'Suona ogni volta che la musica va. Buono per esercitarsi',
      ),
      (
        'Conteggio',
        'Se premi Rec a musica ferma, senti prima una battuta di click, 1 2 3 4, e poi comincia a scrivere. Ti dà il tempo di portare le mani sui pad. Se la musica sta già suonando non fa nulla',
      ),
    ],
  ),
  (
    title: 'Forza e livelli',
    steps: [],
    text: [],
    controls: [
      (
        'Piano, Normale, Forte',
        'La forza delle prossime note, suonate o scritte a mano. La griglia le mostra in tre colori',
      ),
      (
        '16 livelli, sopra i pad',
        'Tutti i pad suonano il suono scelto, da piano in basso a sinistra a forte in alto a destra',
      ),
    ],
  ),
  (
    title: 'Come risponde un pad',
    steps: [],
    text: [
      'Apri Suona e seleziona un pad suonandolo, oppure con Shift + pad per selezionarlo in silenzio. Queste scelte valgono solo per quel pad e si salvano con il progetto.',
      'Un pad non si sovrappone mai a se stesso: se lo colpisci di nuovo, taglia il colpo precedente e ricomincia. Per tagliare anche altri pad c\'è Choke, spiegato nel prossimo capitolo.',
    ],
    controls: [
      (
        'Suona fino in fondo',
        'Basta un tocco e il suono si sente tutto. Adatto alla batteria',
      ),
      (
        'Suona finché lo tieni',
        'Il suono si ferma quando lasci. Adatto a note, voci e suoni lunghi',
      ),
      (
        'Loop',
        'Quando finisce, il suono ricomincia da solo. Colpisci ancora il pad per fermarlo. Con Suona finché lo tieni dura quanto lo tieni premuto',
      ),
      (
        'Ripetizione',
        'Finché tieni un pad, si ripete a tempo alla velocità che scegli. Adatta a charleston veloci e rullate',
      ),
      (
        '16 livelli',
        'Il suono selezionato va su tutti i pad, da piano a forte. I pad del BeatBox non sentono quanto colpisci forte, quindi è questo il modo di suonare con dinamica',
      ),
    ],
  ),
  (
    title: 'Choke: un suono ne ferma un altro',
    steps: [
      'Apri Suona e seleziona il pad 15 del Gruppo A, il charleston chiuso (Hat). Metti Choke su 1.',
      'Seleziona il pad 16, il charleston aperto (Open hat), e metti Choke su 1 anche lì.',
      'Colpisci il 16 e subito dopo il 15: il charleston aperto si ferma di colpo.',
      'Per sentirlo ancora meglio, fai lo stesso con due accordi del Gruppo C. Senza choke si accavallano, con il choke ognuno prende il posto di quello prima.',
    ],
    text: [
      'Pensa al charleston di una batteria: due piatti che, aperti, continuano a risuonare. Quando il batterista li chiude con il piede, il suono si ferma. Non possono risuonare aperti ed essere chiusi nello stesso momento. Choke fa questo con i pad: in inglese vuol dire "soffocare".',
      'Il numero è il nome di una famiglia. I pad con lo stesso numero si fermano a vicenda: quando uno parte, qualunque altro della sua famiglia che sta ancora suonando si zittisce. Le famiglie sono quattro, da 1 a 4. No vuol dire che il pad non ferma nessuno e nessuno ferma lui.',
      'Il numero non è una forza: 4 non taglia più di 1. Servono numeri diversi solo per avere famiglie separate, per esempio 1 per i charleston e 2 per il basso.',
      'Funziona anche tra gruppi diversi: un pad del Gruppo A e uno del Gruppo B, tutti e due con 1, si fermano a vicenda. Vale sia quando suoni tu sia quando suona il pattern.',
      'Non scrivere due pad della stessa famiglia sullo stesso passo: se ne sentirebbe uno solo.',
    ],
    controls: [
      (
        'Charleston aperto e chiuso',
        'L\'uso classico. Fa sembrare vera la batteria',
      ),
      (
        'Basso',
        'Dai lo stesso numero a tutte le note: non si sovrappongono mai e i bassi restano puliti',
      ),
      (
        'Accordi e campioni lunghi',
        'Quello nuovo sostituisce quello vecchio, senza impasto',
      ),
      (
        'Fette di una canzone',
        'Quando tagli una canzone sui pad, la fetta nuova ferma quella prima, come se spostassi la puntina su un disco',
      ),
      (
        'Fermare un loop',
        'Un pad in Loop si zittisce quando colpisci un altro pad della sua famiglia',
      ),
      (
        'Dal BeatBox',
        'Un colpo breve di cc7, in tutte le pagine tranne Sequencer: No, 1, 2, 3, 4 e poi di nuovo No, per il pad selezionato',
      ),
    ],
  ),
  (
    title: 'Mixer: bilancia i gruppi',
    steps: [
      'Abbassa un po\' tutto, poi alza la batteria finché ti convince.',
      'Aggiungi il basso: abbastanza da sentirlo nella pancia, senza coprire la cassa.',
      'Aggiungi per ultimi accordi ed effetti, più piano di quanto ti verrebbe.',
      'Guarda il livello in alto: se diventa rosso il suono può gracchiare. Abbassa Master o i gruppi.',
    ],
    text: [
      'Un progetto suona meglio quando ogni parte ha il suo posto. Volume decide che cosa sta davanti, Panorama che cosa sta a sinistra e a destra.',
    ],
    controls: [
      (
        'Volume',
        'Quanto è forte tutto il gruppo. Il volume di un singolo pad è sulle manopole, nella pagina Suono',
      ),
      (
        'Panorama',
        'Sinistra o destra. Tieni cassa e basso al centro e sposta appena il resto',
      ),
      (
        'Muto',
        'Zittisce il gruppo mentre il suo pattern va avanti. Far rientrare la batteria dopo una battuta senza è un trucco che funziona sempre. Dal BeatBox: Shift + da cc1 a cc4',
      ),
      ('Effetto 1 e 2', 'Due effetti solo per quel gruppo, uno dopo l\'altro'),
      (
        'Master',
        'Volume ed effetti su tutto insieme. I suoi due effetti sono anche quelli che il joystick piega',
      ),
    ],
  ),
  (
    title: 'Gli effetti, uno per uno',
    steps: [],
    text: [
      'Ogni effetto ha un solo comando, Quantità. Attivo serve per confrontare il suono con e senza. Parti da poco: un effetto è giusto quando ti manca appena lo spegni.',
    ],
    controls: [
      (
        'Filtro',
        'A metà non fa nulla. Più in basso toglie gli acuti e tutto diventa scuro, come sentito dalla stanza accanto. Più in alto toglie i bassi e tutto diventa sottile',
      ),
      (
        'Reverb',
        'Il riverbero di una stanza, da piccola a enorme. Bene su rullante, battiti di mani e accordi, raramente sul basso',
      ),
      (
        'Delay',
        'Ripete il suono a tempo con la musica, sempre più volte. Bene su note corte e voci',
      ),
      (
        'Overdrive',
        'Spinge il suono finché si distorce, come un amplificatore a tutto volume. Dà corpo a basso e batteria',
      ),
      (
        'Bit crusher',
        'Rende il suono ruvido e digitale, come un vecchio videogioco',
      ),
      (
        'Lo-fi tape',
        'Una cassetta consumata: meno acuti, meno bassi e un\'intonazione che ondeggia appena',
      ),
      (
        'Isolatore',
        'A metà non fa nulla. Più in basso toglie gli acuti, più in alto toglie i bassi. A differenza del filtro lascia al loro posto i suoni medi, come sul mixer di un DJ',
      ),
      (
        'Compressor',
        'Avvicina i suoni forti e quelli piano. Il suono diventa più denso e sembra più forte',
      ),
    ],
  ),

  (
    title: 'Effetti al volo',
    steps: [],
    text: [
      'In qualsiasi pagina tieni premuto cc7 e premi uno dei primi otto pad: tutto cambia finché non lasci il pad. Con il pad premuto puoi lasciare cc7 e continuare a suonare. Muovi il joystick per rendere l\'effetto più debole o più forte.',
      'Sullo schermo, scegli Effetti al volo sopra i pad. Non vengono scritti nel pattern, ma Registra su file e Registra il loop li sentono.',
    ],
    controls: [
      ('Pad 1 e 2', 'Ovattato, sottile'),
      ('Pad 3, 4 e 5', 'Ripetono l\'ultimo quarto, ottavo o sedicesimo'),
      ('Pad 6', 'Spezza il suono in sedicesimi'),
      ('Pad 7', 'Eco, che si spegne da sola dopo che lasci'),
      ('Pad 8', 'Bit crusher: ruvido, come un vecchio videogioco'),
    ],
  ),

  (
    title: 'Comandi del BeatBox: tutte le pagine tranne Sequencer',
    steps: [],
    text: [],
    controls: [
      ('16 pad', 'Suonano i suoni del gruppo'),
      ('Shift + pad', 'Seleziona un pad senza suonarlo'),
      ('Da cc1 a cc4', 'Gruppo A, B, C, D'),
      ('cc5', 'Avvia o ferma. Nella pagina Brano suona il brano'),
      (
        'cc6',
        'Loop del pad selezionato. Per fermarlo colpisci di nuovo il pad',
      ),
      (
        'Tieni cc6 + pad, in Campiona',
        'Registra su quel pad finché lo tieni premuto',
      ),
      ('Tieni cc7 + pad da 1 a 8', 'Effetti al volo'),
      (
        'cc7',
        'Un colpo breve. Choke: i pad con lo stesso numero si interrompono a vicenda',
      ),
      ('Shift + da cc1 a cc4', 'Mette in muto un gruppo'),
      ('Shift + cc5', 'Rec: scrive nel pattern'),
      ('Shift + cc6', 'Ripetizione: il pad tenuto premuto si ripete a tempo'),
      ('Shift + cc7', 'Metronomo: spento, mentre registri, sempre'),
    ],
  ),

  (
    title: 'Comandi del BeatBox: pagina Sequencer',
    steps: [],
    text: [
      'I numeri dei pad sono quelli stampati sul BeatBox: l\'1 è in alto a sinistra.',
    ],
    controls: [
      ('cc1, cc2, cc3', 'Avvia, ferma, Rec'),
      ('Tieni cc4 + pad da 1 a 6', 'Durata: 1, 2, 4, 8, 16 o 32 battute'),
      ('Tieni cc5 + pad', 'Pattern da 1 a 16'),
      ('Tieni cc6 + pad da 1 a 4', 'Gruppo A, B, C, D'),
      ('Tieni cc7 + pad da 1 a 8', 'Effetti al volo'),
      (
        'cc7',
        'Un colpo breve. Modo passi: i 16 pad sono i 16 passi del suono selezionato',
      ),
      ('Shift + cc1', 'Batte il tempo'),
      ('Shift + cc2', 'Ripristina'),
      ('Shift + cc3', 'Rec'),
      ('Shift + cc4, cc5, cc6', 'Piano, normale, forte'),
      ('Shift + cc7', 'Annulla'),
    ],
  ),

  (
    title: 'Joystick',
    steps: [],
    text: [
      'Il joystick fa due cose, Naviga ed Effetti. Lo schermo mostra sempre quale è attiva e che cosa fa ogni direzione. Per cambiare, tieni premuto il joystick per mezzo secondo.',
      'Naviga si muove nella pagina, un passo per ogni spinta, e continua finché lo tieni spinto.',
    ],
    controls: [
      ('Shift + sinistra o destra', 'Pagina precedente o successiva, sempre'),
      ('Suona', 'Si sposta sui pad. Premi per ascoltare'),
      (
        'Sequencer',
        'Sinistra e destra cambiano battuta, su e giù cambiano suono',
      ),
      ('Brano', 'Sceglie una scena. Premi per suonare da lì'),
      (
        'Campiona',
        'Su e giù scorrono i suoni e li fanno sentire. Premi per metterne uno sul pad',
      ),
      (
        'Mixer',
        'Sinistra e destra scelgono il gruppo, su e giù il suo volume. Premi per il muto',
      ),
      ('Progetti', 'Su e giù scelgono un progetto. Premi per aprirlo'),
      (
        'Effetti, in ogni pagina',
        'Sinistra e destra piegano il primo effetto master, su e giù il secondo. Quando lasci, il suono torna com\'era',
      ),
      (
        'Effetti, premi',
        'Blocca il suono dove si trova. Puoi passare a Naviga e tenerlo; premi di nuovo in Effetti per liberarlo',
      ),
    ],
  ),

  (
    title: 'Manopole',
    steps: [],
    text: [
      'Tieni Shift e premi una manopola per cambiare che cosa fanno tutte e quattro: la prima apre Volumi, la seconda Effetti, la terza Suono, la quarta Inviluppo.',
    ],
    controls: [
      (
        'Volumi',
        'I quattro gruppi. Con Shift, il bilanciamento tra destra e sinistra',
      ),
      (
        'Shift, in Sequencer',
        'Tempo, swing, volume master e bilanciamento del gruppo',
      ),
      (
        'Effetti',
        'Due effetti del gruppo e due su tutto. Premi una manopola per spegnere il suo effetto',
      ),
      ('Suono', 'Volume, intonazione, inizio e fine del pad selezionato'),
      (
        'Inviluppo',
        'Attacco, decadimento, sostegno e rilascio del pad selezionato',
      ),
      ('Premere una manopola', 'Torna al valore di partenza'),
    ],
  ),

  (
    title: 'Campiona i tuoi suoni',
    steps: [
      'Apri Campiona e seleziona un pad con Shift + pad, oppure suonandolo.',
      'Premi Registra dal microfono, fai il suono e ferma. Oppure premi Importa audio e scegli uno o più file: vanno su quel pad e su quelli dopo.',
      'Trascina i bordi della forma d\'onda per tenere solo la parte che vuoi. Per essere preciso allarga due dita o premi Ingrandisci; Vedi l\'inizio e Vedi la fine ti portano ai bordi.',
      'Per distribuire un suono lungo sui pad, scegli come tagliarlo e premi Metti le fette su questo gruppo.',
      'Dagli forma con l\'inviluppo: l\'attacco lo fa entrare piano, il decadimento lo porta al livello di sostegno, il rilascio lo sfuma quando lasci il pad.',
    ],
    text: [
      'Il BeatBox ha anche un ingresso audio, che il computer vede come un dispositivo separato dalle casse e con un nome simile. Per usarlo scegli quello USB in Ingresso, nella pagina Campiona. Casse e ingresso si scelgono separatamente, quindi puoi ascoltare dal BeatBox e registrare dal telefono, o il contrario.',
      'Dal BeatBox: tieni premuto cc6, poi tieni premuto un pad. Registra finché non lo lasci. Puoi anche farlo aspettare un suono, o fermarlo da solo dopo qualche battuta.',
      'Dopo la prima registrazione l\'ingresso resta aperto, così la prossima parte subito. La pagina lo dice sempre, e l\'ingresso si chiude quando la lasci. Mentre è aperto, Recupera gli ultimi 25 secondi salva quello che hai suonato senza registrare.',
      'Suonando è il quarto modo di tagliare: premi Preparati, fai partire il suono con un pad e premi un pad nuovo dove vuoi un taglio.',
      'Il rilascio si sente sui pad impostati su "Suona finché lo tieni", nella pagina Suona.',
      'Se i suoni sono in un file zip, aprilo prima e poi scegli i file che contiene.',
      'Salva il gruppo come kit per usare gli stessi suoni in altri progetti.',
    ],
    controls: [],
  ),
  (
    title: 'Taglia un suono sui pad',
    steps: [
      'Metti un suono lungo su un pad: qualche battuta di batteria, una frase, un pezzo di musica.',
      'Sposta i bordi rossi perché cominci esattamente sul primo colpo.',
      'Scegli uno dei quattro modi qui sotto. Le linee sulla forma d\'onda mostrano dove verrà tagliato.',
      'Premi Metti le fette su questo gruppo. La prima fetta va sul pad 1, in alto a sinistra, poi si segue l\'ordine dei numeri stampati.',
      'Suona le fette in un ordine nuovo. Dai a tutte lo stesso Choke perché non si sovrappongano.',
    ],
    text: [
      'Il suono originale non viene toccato: ogni pad ricorda solo da dove partire e dove fermarsi. Le fette prendono il posto dei suoni del gruppo, e Annulla li riporta.',
    ],
    controls: [
      (
        'Parti uguali',
        '2, 4, 8 o 16 fette della stessa durata. Per un loop che è già a tempo',
      ),
      (
        'Sugli attacchi',
        'Taglia dove comincia un nuovo colpo. Se ne trova troppi o troppo pochi, muovi Sensibilità. Per batterie e note pizzicate',
      ),
      (
        'A mano',
        'Tocca dove vuoi il taglio, tocca un taglio per toglierlo. Per voci e punti difficili; prima ingrandisci',
      ),
      (
        'Suonando',
        'Premi Preparati, fai partire il suono con un pad e premi un pad nuovo ogni volta che vuoi un taglio. Per tagliare a orecchio',
      ),
    ],
  ),
  (
    title: 'Inviluppo: la forma di un suono',
    steps: [
      'Nella pagina Campiona scegli un pad e premi una delle forme pronte sotto Parti da. Suona il pad e ascolta.',
      'Trascina i tre punti del disegno: il primo è l\'attacco, il secondo decadimento e sostegno insieme, il terzo il rilascio.',
      'Apri Filtro o Intonazione per far muovere anche quelli a ogni colpo.',
    ],
    text: [
      'L\'inviluppo dice come si muove un suono da quando premi il pad a quando tace. Può muovere tre cose: il volume, un filtro e l\'intonazione.',
      'Sui comandi i tempi brevi hanno più spazio, perché lì pochi millesimi cambiano tutto. Un secondo ha 1000 millesimi (ms).',
      'Annulla riporta indietro tutto, e Suono originale rimette il pad com\'era all\'inizio, tranne volume, bordi e intonazione di base.',
    ],
    controls: [
      (
        'Attacco',
        'Quanto ci mette ad arrivare al volume pieno. A 0 parte subito, più in alto entra sfumando',
      ),
      (
        'Tenuta',
        'Quanto resta al volume pieno prima di scendere. Pochi millesimi rendono la batteria più piena',
      ),
      ('Decadimento', 'Quanto ci mette a scendere al sostegno'),
      (
        'Sostegno',
        'Il volume a cui resta dopo. È un livello, non un tempo. Al 100% non scende, a 0 il suono finisce con il decadimento',
      ),
      (
        'Rilascio',
        'Quanto ci mette a sfumare quando lasci. Si sente solo con Suona finché lo tieni',
      ),
      (
        'Curva',
        'A 0 il volume si muove in linea retta. Più in alto si muove veloce all\'inizio e piano alla fine, come gli strumenti veri',
      ),
      (
        'Filtro: frequenza e risonanza',
        'Dove taglia il filtro, e quanto mette in risalto quel punto. Con molta risonanza fischia',
      ),
      (
        'Filtro: movimento',
        'Di quanto l\'inviluppo sposta la frequenza. Sopra 0 si apre e si richiude, sotto 0 il contrario. È il «wah» dei sintetizzatori',
      ),
      (
        'Intonazione',
        'Il suono parte più acuto o più grave e scivola fino alla sua nota. Da 12 a 24 semitoni in 50 ms danno più botta a una cassa; dal basso sembra una voce che sale',
      ),
      (
        'Forme pronte',
        'Corto e secco per batteria e bassi asciutti, Più botta per cassa e rullante, Morbido per gli accordi, Entra piano per suoni che crescono, Pizzicato per un filtro che si chiude',
      ),
    ],
  ),
  (
    title: 'Kit: riusa i tuoi suoni',
    steps: [],
    text: [
      'Un kit conserva i 16 suoni di un gruppo e il modo in cui ogni pad li suona: volume, intonazione, bordi, inviluppo, choke. Non conserva i pattern, né il volume e gli effetti del gruppo.',
      'Nella pagina Campiona salva il gruppo come kit e dagli un nome. In qualsiasi progetto scegli il gruppo e premi Carica.',
      'Caricare un kit cambia i suoni ma non le note: è un bel modo di sentire lo stesso ritmo con un\'altra batteria. Annulla riporta i suoni di prima.',
    ],
    controls: [],
  ),

  (
    title: 'Metti il loop su un pad',
    steps: [
      'In Sequencer, sotto la griglia, scegli Tutto o un gruppo e premi Registra il loop.',
      'Suona due volte: la prima riempie gli echi, la seconda viene registrata della durata esatta.',
      'Premi il pad che dovrà suonarlo, in qualsiasi gruppo.',
    ],
    text: [
      'Gli effetti sono già dentro il suono, quindi puoi spegnerli e ripartire da lì.',
    ],
    controls: [],
  ),
  (
    title: 'Quattro modi di registrare, e quando usarli',
    steps: [],
    text: [
      'L\'app può registrare quattro cose diverse. Se non trovi quello che hai registrato, probabilmente ne volevi un\'altra.',
    ],
    controls: [
      (
        'Rec',
        'In alto. Scrive nel pattern quali pad colpisci e quando. Non registra l\'audio: puoi ancora cambiare suoni e velocità',
      ),
      (
        'Registra dal microfono',
        'Nella pagina Campiona. Registra un suono vero e lo mette su un pad',
      ),
      (
        'Registra il loop',
        'Nella pagina Sequencer. Trasforma in un suono quello che sta suonando e lo mette su un pad, effetti compresi',
      ),
      (
        'Registra su file',
        'In alto. Registra tutto quello che senti finché non lo fermi e salva un file WAV da condividere o usare altrove',
      ),
    ],
  ),

  (
    title: 'Suona melodie in una scala',
    steps: [],
    text: [
      'Nella pagina Suona attiva Melodico: il suono scelto va su tutti i 16 pad, ognuno con la sua nota. I nomi contano il suono originale come un Do (C).',
      'Scegli una scala per togliere le note che non ne fanno parte. Il pattern ricorda i pad, non le note: se cambi scala cambia anche quello che hai già scritto in quel gruppo.',
    ],
    controls: [],
  ),

  (
    title: 'Costruisci un brano intero',
    steps: [
      'Crea qualche pattern in Sequencer, per esempio 1 per la strofa e 2 per il ritornello.',
      'Apri Brano e premi Aggiungi una scena: prende i pattern attivi in quel momento.',
      'Cambia i pattern e il numero di battute di ogni scena, poi duplica e sposta le scene.',
      'Premi Avvia. Per salvare il risultato in un file WAV, premi prima Registra su file.',
    ],
    text: [],
    controls: [],
  ),
  (
    title: 'Che cosa riporta indietro Annulla',
    steps: [],
    text: [
      'Annulla e Ripristina ricordano le ultime 100 modifiche al progetto aperto, una alla volta. Se apri un altro progetto si riparte da zero.',
    ],
    controls: [
      (
        'Riporta indietro',
        'Note, pattern svuotati, suoni sui pad, impostazioni dei pad, fette, kit caricati, scale e scene',
      ),
      (
        'Non tocca',
        'Volume ed effetti dei gruppi e del master, velocità e swing. Si muovono mentre suoni, e tornare indietro li cambierebbe sotto le mani',
      ),
      (
        'Suoni, kit e progetti eliminati',
        'Non tornano. Per questo l\'app chiede prima conferma',
      ),
    ],
  ),

  (
    title: 'Salva e condividi',
    steps: [],
    text: [
      'I progetti si salvano da soli su questo dispositivo. Se togli l\'app se ne vanno con lei, quindi salva un backup ogni tanto.',
      'Nella pagina Progetti, Condividi progetto crea un solo file con il progetto e i suoi suoni. Chiunque può aprirlo con Apri un file.',
    ],
    controls: [],
  ),

  (
    title: 'Passa a un altro dispositivo',
    steps: [
      'Sul vecchio dispositivo apri Progetti e premi Salva tutto. Ottieni un solo file ZIP.',
      'Copia il file sul nuovo dispositivo, per esempio con una chiavetta USB o un cloud.',
      'Sul nuovo apri Open BeatBox, poi Progetti, e premi Apri un file. Non serve aprire lo ZIP prima.',
      'Collega il BeatBox e scegli le sue casse nella pagina Impostazioni: dipendono dal dispositivo.',
    ],
    text: [
      'Il file contiene tutti i progetti con pattern, scene ed effetti, i suoni che hai registrato o importato, i tuoi kit e le tue impostazioni.',
      'Il ripristino non elimina mai nulla. Se un progetto è diverso sui due dispositivi li tieni entrambi, e quello del backup ha la data nel nome.',
      'I suoni al suo interno sono normali file WAV, quindi puoi usarli anche in altri programmi.',
    ],
    controls: [],
  ),
  (
    title: 'Le impostazioni, spiegate',
    steps: [],
    text: [],
    controls: [
      ('Lingua', 'Italiano, inglese o quella del dispositivo. Cambia subito'),
      (
        'Suona attraverso',
        'Da dove esce il suono. Scegli l\'uscita USB per sentirlo dal BeatBox',
      ),
      (
        'Buffer',
        'Quanto suono viene preparato in anticipo. Piccolo risponde prima ma può gracchiare, grande è più sicuro ma più lento. Prova 64 o 128, e sali se senti crepitii',
      ),
      (
        'Dal colpo alle casse',
        'Il tempo misurato dall\'app, in millesimi di secondo. Sotto i 30 quasi non lo noti',
      ),
      (
        'Correzione',
        'Se le note finiscono in anticipo o in ritardo, suona otto volte a tempo con il click. Sposta solo dove vengono scritti i colpi, non quanto presto li senti',
      ),
      ('Inverti', 'Se il joystick va al contrario su uno dei suoi assi'),
      (
        'Messaggi ricevuti',
        'Che cosa sta mandando il BeatBox. Aiuta a capire se un comando funziona',
      ),
    ],
  ),

  (
    title: 'Senza BeatBox',
    steps: [],
    text: [],
    controls: [
      (
        '1 2 3 4, Q W E R, A S D F, Z X C V',
        'I 16 pad, nella stessa posizione',
      ),
      ('Barra spaziatrice', 'Avvia e ferma'),
      ('Backspace, oppure Ctrl o Cmd + Z', 'Annulla. Con Shift ripristina'),
      ('Doppio tocco su una manopola', 'Come premerla'),
    ],
  ),

  (
    title: 'Se qualcosa non funziona',
    steps: [],
    text: [],
    controls: [
      (
        'I pad non suonano e c\'è una luce arancione accesa',
        'Il BeatBox è in Mode 2. Tieni premuto Shift e premi il joystick per tornare in Mode 1.',
      ),
      (
        'Il joystick va al contrario',
        'Apri la pagina Impostazioni e inverti sinistra e destra oppure su e giù.',
      ),
      (
        'Tutto suona ovattato o pieno d\'eco',
        'Forse il joystick ha bloccato un effetto. Scegli Effetti sopra il joystick sullo schermo e premi il lucchetto rosso.',
      ),
      (
        'Il BeatBox non viene trovato',
        'Controlla che sia acceso e che il cavo trasmetta i dati. Chiudi gli altri programmi musicali.',
      ),
      (
        'Il suono esce dal telefono o dal computer',
        'Scegli le casse nella pagina Impostazioni. Se non sono nella lista, spegni e riaccendi il BeatBox.',
      ),
      (
        'Il suono arriva in ritardo',
        'Casse e cuffie Bluetooth aggiungono sempre un ritardo. Usa un cavo o le casse del BeatBox.',
      ),
      (
        'I miei colpi finiscono in anticipo o in ritardo',
        'Nella pagina Impostazioni premi Suona a tempo con il click e colpisci un pad insieme ai click, otto volte. L\'app misura il ritardo e lo corregge.',
      ),
      ('Si sente un clic mentre registri', 'È il metronomo. Spegnilo in alto.'),
    ],
  ),
];
