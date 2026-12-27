import 'dart:ui';

import '../application/knobs.dart';
import '../application/ports.dart';
import '../application/sides.dart';
import '../application/state.dart';
import '../domain/clock.dart';
import '../domain/effects.dart';
import '../domain/envelope.dart';
import '../domain/pattern.dart';
import '../domain/project.dart';
import '../domain/scales.dart';
import 'widgets/envelope_editor.dart';

bool _italian = true;

/// Chooses the language of every text. Null follows the device.
void useLanguage(String? language) => _italian =
    (language ?? PlatformDispatcher.instance.locale.languageCode) == 'it';

bool get isItalian => _italian;

/// Every text of the interface, in English and in Italian side by side.
String _t(String en, String it) => _italian ? it : en;

String groupName(int group) => 'ABCD'[group];

const _notes = [
  'C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B', //
];

/// Name of a note, given how far it is from the original sound, which counts as C3.
String noteName(int semitones) =>
    '${_notes[semitones % 12]}${3 + (semitones / 12).floor()}';

abstract final class Strings {
  static String page(AppPage page) => switch (page) {
    AppPage.perform => _t('Play', 'Suona'),
    AppPage.sequence => 'Sequencer',
    AppPage.song => _t('Song', 'Brano'),
    AppPage.mixer => 'Mixer',
    AppPage.projects => _t('Projects', 'Progetti'),
    AppPage.sample => _t('Sample', 'Campiona'),
    AppPage.settings => _t('Settings', 'Impostazioni'),
    AppPage.guide => _t('Guide', 'Guida'),
  };

  static String knobPage(KnobPage page) => switch (page) {
    KnobPage.mixer => _t('Volumes', 'Volumi'),
    KnobPage.effects => _t('Effects', 'Effetti'),
    KnobPage.sound => _t('Sound', 'Suono'),
    KnobPage.envelope => _t('Envelope', 'Inviluppo'),
  };

  static String side(SideCommand command) {
    final group = groupName(command.group ?? 0);
    return switch (command.action) {
      SideAction.selectGroup => _t('Group $group', 'Gruppo $group'),
      SideAction.muteGroup => _t('Mute $group', 'Muto $group'),
      SideAction.play => play,
      SideAction.stop => stop,
      SideAction.record => record,
      SideAction.loop => 'Loop',
      SideAction.choke => 'Choke',
      SideAction.roll => _t('Repeat', 'Ripeti'),
      SideAction.metronome => 'Click',
      SideAction.steps => _t('Steps', 'Passi'),
      SideAction.undo => undo,
      SideAction.redo => redo,
      SideAction.tap => _t('Tap', 'Tempo'),
      SideAction.soft => accent(Accent.soft),
      SideAction.normal => accent(Accent.normal),
      SideAction.loud => accent(Accent.loud),
      SideAction.length => _t('Length', 'Durata'),
      SideAction.pattern => 'Pattern',
      SideAction.group => _t('Group', 'Gruppo'),
    };
  }

  static String knob(Knob knob) {
    final number = knob.index + 1;
    return switch (knob.target) {
      KnobTarget.groupVolume => _t(
        'Group ${groupName(knob.index)}',
        'Gruppo ${groupName(knob.index)}',
      ),
      KnobTarget.groupPan => 'Pan ${groupName(knob.index)}',
      KnobTarget.groupEffect => _t('Effect $number', 'Effetto $number'),
      KnobTarget.masterEffect => 'Master $number',
      KnobTarget.tempo => 'Tempo',
      KnobTarget.swing => 'Swing',
      KnobTarget.master => 'Master',
      KnobTarget.volume => 'Volume',
      KnobTarget.pitch => _t('Pitch', 'Intonaz.'),
      KnobTarget.attack => _t('Attack', 'Attacco'),
      KnobTarget.decay => _t('Decay', 'Decad.'),
      KnobTarget.sustain => _t('Sustain', 'Sostegno'),
      KnobTarget.release => _t('Release', 'Rilascio'),
      KnobTarget.start => _t('Start', 'Inizio'),
      KnobTarget.end => _t('End', 'Fine'),
    };
  }

  static String effect(EffectType type) => switch (type) {
    EffectType.none => _t('None', 'Nessuno'),
    EffectType.filter => _t('Filter', 'Filtro'),
    EffectType.reverb => 'Reverb',
    EffectType.delay => 'Delay',
    EffectType.overdrive => 'Overdrive',
    EffectType.bitcrusher => 'Bit crusher',
    EffectType.lofi => 'Lo-fi tape',
    EffectType.isolator => _t('Isolator', 'Isolatore'),
    EffectType.compressor => 'Compressor',
  };

  static String punch(PunchEffect effect) => switch (effect) {
    PunchEffect.lowpass => _t('Muffled', 'Ovattato'),
    PunchEffect.highpass => _t('Thin', 'Sottile'),
    PunchEffect.repeat4 => _t('Repeat 1/4', 'Ripeti 1/4'),
    PunchEffect.repeat8 => _t('Repeat 1/8', 'Ripeti 1/8'),
    PunchEffect.repeat16 => _t('Repeat 1/16', 'Ripeti 1/16'),
    PunchEffect.gate => _t('Chop', 'Singhiozzo'),
    PunchEffect.echo => _t('Echo', 'Eco'),
    PunchEffect.crush => _t('Crush', 'Crusher'),
  };

  static String grid(Grid grid) => switch (grid) {
    Grid.eighthTriplet => _t('1/8 triplets', '1/8 terzine'),
    Grid.sixteenthTriplet => _t('1/16 triplets', '1/16 terzine'),
    Grid.free => _t('Free', 'Libera'),
    _ => grid.id,
  };

  static String scale(Scale scale) => switch (scale) {
    Scale.chromatic => _t('All notes', 'Tutte le note'),
    Scale.major => _t('Major', 'Maggiore'),
    Scale.minor => _t('Minor', 'Minore'),
    Scale.majorPentatonic => _t('Major pentatonic', 'Pentatonica maggiore'),
    Scale.minorPentatonic => _t('Minor pentatonic', 'Pentatonica minore'),
    Scale.blues => 'Blues',
  };

  static String accent(Accent accent) => switch (accent) {
    Accent.soft => _t('Soft', 'Piano'),
    Accent.normal => _t('Normal', 'Normale'),
    Accent.loud => _t('Loud', 'Forte'),
  };

  static String metronome(MetronomeMode mode) => switch (mode) {
    MetronomeMode.off => _t('Click: off', 'Click: spento'),
    MetronomeMode.recording => _t('Click: with Rec', 'Click: solo con Rec'),
    MetronomeMode.always => _t('Click: always', 'Click: sempre'),
  };

  static String stickMode(StickMode mode) => switch (mode) {
    StickMode.navigate => _t('Navigate', 'Naviga'),
    StickMode.effects => _t('Effects', 'Effetti'),
  };

  static String notice(Notice notice) => switch (notice) {
    Notice.saveFailed => _t(
      'The project could not be saved. The device may be out of space.',
      'Non riesco a salvare il progetto. Lo spazio potrebbe essere finito.',
    ),
    Notice.soundUnreadable => _t(
      'One of the files is not audio that can be read here.',
      'Uno dei file non è un audio che riesco a leggere.',
    ),
    Notice.soundInUse => _t(
      'This sound is on a pad, in a kit or in another project. Change that first, then delete it.',
      'Questo suono è su un pad, in un kit o in un altro progetto. Cambia prima quello, poi '
          'eliminalo.',
    ),
    Notice.microphoneFailed => _t(
      'The microphone could not be used. Check its permission in the settings of the device.',
      'Non riesco a usare il microfono. Controlla il permesso nelle impostazioni del dispositivo.',
    ),
    Notice.nothingToRecover => _t(
      'Nothing was heard in the last 25 seconds.',
      'Negli ultimi 25 secondi non si è sentito nulla.',
    ),
    Notice.loopFailed => _t(
      'The loop could not be recorded. Check that the pattern has some notes and try again.',
      'Non riesco a registrare il loop. Controlla che nel pattern ci siano delle note e riprova.',
    ),
    Notice.captureFailed => _t(
      'Nothing was recorded. Play something and try again.',
      'Non è stato registrato nulla. Suona qualcosa e riprova.',
    ),
    Notice.importFailed => _t(
      'That file is not from Open BeatBox, or it is damaged. Nothing was changed.',
      'Questo file non viene da Open BeatBox oppure è danneggiato. Non è stato cambiato nulla.',
    ),
    Notice.backupFailed => _t(
      'The file could not be finished. The device may be out of space.',
      'Non riesco a completare il file. Lo spazio potrebbe essere finito.',
    ),
    Notice.openFailed => _t(
      'The project could not be opened.',
      'Non riesco ad aprire il progetto.',
    ),
  };

  static String device(AudioDevice output) => switch (output.kind) {
    DeviceKind.builtIn => _t(
      'Of this device: ${output.name}',
      'Di questo dispositivo: ${output.name}',
    ),
    DeviceKind.headphones => _t('Headphones', 'Cuffie'),
    DeviceKind.usb => 'USB: ${output.name}',
    DeviceKind.bluetooth => 'Bluetooth: ${output.name}',
    DeviceKind.hdmi => 'HDMI: ${output.name}',
    DeviceKind.other => output.name,
  };

  static String get play => _t('Play', 'Avvia');
  static String get stop => _t('Stop', 'Ferma');
  static const record = 'Rec';
  static String get undo => _t('Undo', 'Annulla');
  static String get redo => _t('Redo', 'Ripristina');
  static String get cancel => _t('Cancel', 'Annulla');
  static const ok = 'OK';
  static const pads = 'Pad';
  static const shift = 'Shift';
  static String get empty => _t('Empty', 'Vuoto');
  static String get tap => _t('Tap the tempo', 'Batti il tempo');
  static String countIn({required bool on}) => on
      ? _t('Count-in: on', 'Conteggio: sì')
      : _t('Count-in: off', 'Conteggio: no');
  static String get showPanel => _t('Show the BeatBox', 'Mostra il BeatBox');
  static String get hidePanel => _t('Hide the BeatBox', 'Nascondi il BeatBox');
  static String get close => _t('Close', 'Chiudi');

  static String get padSounds => _t('Sounds', 'Suoni');
  static String get padLevels => _t('16 levels', '16 livelli');
  static String get padPunch => _t('Live effects', 'Effetti al volo');

  static String get chooseSound =>
      _t('Sound on this pad', 'Suono di questo pad');
  static String get whenPressed => _t('When pressed', 'Quando lo premi');
  static String get oneShot => _t('Plays to the end', 'Suona fino in fondo');
  static String get gate => _t('Plays while held', 'Suona finché lo tieni');
  static const choke = 'Choke';
  static const loop = 'Loop';
  static String get chokeHint => _t(
    'Choke: pads with the same number stop each other, like an open hat when you close it.',
    'Choke: i pad con lo stesso numero si fermano a vicenda, come un charleston aperto quando lo '
        'chiudi.',
  );
  static String get chokeNone => _t('Off', 'No');
  static String get melodic => _t(
    'Melodic: one sound across all 16 pads',
    'Melodico: un solo suono su tutti i 16 pad',
  );
  static String get root => _t('Lowest note', 'Nota più bassa');
  static String get scaleLabel => _t('Scale', 'Scala');
  static String get scaleHint => _t(
    'Names count the original sound as a C3. Changing scale or lowest note also changes the notes '
        'already written in this group.',
    'I nomi contano il suono originale come un Do (C3). Se cambi scala o nota più bassa, cambiano '
        'anche le note già scritte in questo gruppo.',
  );
  static String get roll => _t('Note repeat', 'Ripetizione');
  static String get rollHint =>
      _t('A held pad repeats', 'Il pad tenuto premuto si ripete');
  static String get masterEffects => _t('Master effects', 'Effetti master');
  static String get stickHint => _t(
    'The joystick bends these two when it is set to Effects. Hold it down to switch, press it to '
        'lock the sound where it is.',
    'Il joystick piega questi due quando è su Effetti. Tienilo premuto per cambiare modo, premilo '
        'per bloccare il suono dove si trova.',
  );
  static List<String> get stickAxes => [
    _t('Left and right', 'Sinistra e destra'),
    _t('Up and down', 'Su e giù'),
  ];
  static String get amount => _t('Amount', 'Quantità');
  static String get on => _t('On', 'Attivo');
  static String get groupLabel => _t('Group', 'Gruppo');

  static const kits = 'Kit';
  static String get kitsHint => _t(
    'A kit keeps the 16 sounds of a group and how each pad plays them.',
    'Un kit conserva i 16 suoni di un gruppo e il modo in cui ogni pad li suona.',
  );
  static String get kitName => _t('Name of the kit', 'Nome del kit');
  static String saveKit(int group) => _t(
    'Save group ${groupName(group)} as a kit',
    'Salva il gruppo ${groupName(group)} come kit',
  );
  static String loadKit(int group) =>
      _t('Load on ${groupName(group)}', 'Carica su ${groupName(group)}');
  static String get confirmLoadKit => _t(
    'Replace the sounds of this group?',
    'Sostituire i suoni di questo gruppo?',
  );

  static const pattern = 'Pattern';
  static String get gridLabel => _t('Grid', 'Griglia');
  static const swing = 'Swing';
  static String get writing => _t(
    'Rec is on: what you play on the pads is written here. Press Rec again to stop writing.',
    'Rec è acceso: quello che suoni sui pad viene scritto qui. Premi ancora Rec per smettere.',
  );
  static String get notWriting => _t(
    'Play only plays the loop. To write what you play on the pads, press Rec. Tapping a step '
        'always writes it.',
    'Avvia fa solo suonare il loop. Per scrivere quello che suoni sui pad, premi Rec. Toccare un '
        'passo lo scrive sempre.',
  );
  static String get bar => _t('Bar', 'Battuta');
  static String get previousBar => _t('Previous bar', 'Battuta precedente');
  static String get nextBar => _t('Next bar', 'Battuta successiva');
  static String get length => _t('Length in bars', 'Durata in battute');
  static String get switchAt => _t('Change pattern', 'Cambia pattern');
  static String get switchAtBar =>
      _t('at the next bar', 'alla prossima battuta');
  static String get switchAtLoop => _t('when it ends', 'quando finisce');
  static String get follow => _t('Follow the music', 'Segui la musica');
  static String get stepEntry =>
      _t('Pads write steps', 'I pad scrivono i passi');
  static String get clear => _t('Clear pattern', 'Svuota pattern');

  static String get songHint => _t(
    'A song is a row of scenes. Each scene plays one pattern per group for as many bars as you '
        'like.',
    'Un brano è una fila di scene. Ogni scena suona un pattern per gruppo, per le battute che '
        'vuoi.',
  );
  static String get playSong => _t('Play song', 'Suona il brano');
  static String get stopSong => _t('Stop song', 'Ferma il brano');
  static String get scene => _t('Scene', 'Scena');
  static String get bars => _t('Bars', 'Battute');
  static String get silence => _t('Silence', 'Silenzio');
  static String get playFromHere => _t('Play from here', 'Suona da qui');
  static String get addScene => _t(
    'Add a scene from the active patterns',
    'Aggiungi una scena con i pattern attivi',
  );
  static String get duplicate => _t('Duplicate', 'Duplica');
  static String get moveEarlier => _t('Move earlier', 'Sposta prima');
  static String get moveLater => _t('Move later', 'Sposta dopo');
  static String get remove => _t('Delete', 'Elimina');
  static String get confirmRemove =>
      _t('Delete for good?', 'Eliminare davvero?');

  static const volume = 'Volume';
  static String get pan => _t('Pan', 'Panorama');
  static String get mute => _t('Mute', 'Muto');
  static String effectNumber(int slot) =>
      _t('Effect ${slot + 1}', 'Effetto ${slot + 1}');

  static String get projectName => _t('Project name', 'Nome del progetto');
  static String get newProject => _t('New project', 'Nuovo progetto');
  static String get open => _t('Open', 'Apri');
  static String get current => _t('Open now', 'Aperto ora');
  static String get autosave => _t(
    'Changes are saved on this device by themselves.',
    'Le modifiche si salvano da sole su questo dispositivo.',
  );

  static String get waitingForBox => _t(
    'No BeatBox yet. Switch it on and check that the USB cable carries data.',
    'Nessun BeatBox per ora. Accendilo e controlla che il cavo USB trasmetta i dati.',
  );
  static String connected(List<String> names) =>
      _t('Connected: ${names.join(', ')}', 'Collegato: ${names.join(', ')}');
  static String get modeHint => _t(
    'Some messages do not belong to Mode 1. Hold Shift, press and release the joystick to switch '
        'mode, then try again.',
    'Alcuni messaggi non sono della Mode 1. Tieni premuto Shift, premi e rilascia il joystick per '
        'cambiare modalità, poi riprova.',
  );
  static String get speakers => _t('Speakers', 'Casse');
  static String get outputLabel => _t('Play through', 'Suona attraverso');
  static String get systemDefault => _t('System default', 'Scelta del sistema');
  static const buffer = 'Buffer';
  static String get automatic => _t('Automatic', 'Automatico');
  static String get bufferHint => _t(
    'A smaller buffer answers faster. If you hear crackles, choose a bigger one.',
    'Un buffer più piccolo risponde prima. Se senti dei crepitii, scegline uno più grande.',
  );
  static String latency(Latency latency) {
    final median = latency.median.toStringAsFixed(1);
    final worst = latency.worst.toStringAsFixed(1);
    return _t(
      'From the hit to the speakers: $median ms, at worst $worst ms (${latency.hits} hits).',
      'Dal colpo alle casse: $median ms, nel caso peggiore $worst ms (${latency.hits} colpi).',
    );
  }

  static String dropouts(int count) => _t(
    'Interruptions of the sound: $count',
    'Interruzioni del suono: $count',
  );
  static const stick = 'Joystick';
  static String get stickReverseHint => _t(
    'If the joystick goes the wrong way, reverse it here.',
    'Se il joystick va al contrario, invertilo qui.',
  );
  static String get reverseX =>
      _t('Reverse left and right', 'Inverti sinistra e destra');
  static String get reverseY => _t('Reverse up and down', 'Inverti su e giù');
  static String get messages => _t('Messages received', 'Messaggi ricevuti');
  static String get noMessages =>
      _t('Press something on the BeatBox.', 'Premi qualcosa sul BeatBox.');
  static String get notRecognised => _t('not Mode 1', 'non Mode 1');

  static String cutMode(CutMode mode) => switch (mode) {
    CutMode.even => _t('Equal parts', 'Parti uguali'),
    CutMode.attacks => _t('By attacks', 'Sugli attacchi'),
    CutMode.manual => _t('By hand', 'A mano'),
    CutMode.live => _t('By playing', 'Suonando'),
  };

  static String get attack => _t('Attack', 'Attacco');
  static String get decay => _t('Decay', 'Decadimento');
  static String get sustain => _t('Sustain', 'Sostegno');
  static String get release => _t('Release', 'Rilascio');

  static String get hold => _t('Hold', 'Tenuta');
  static String get curve => _t('Curve', 'Curva');
  static String get presets => _t('Start from', 'Parti da');
  static String preset(EnvelopePreset preset) => switch (preset) {
    EnvelopePreset.plain => _t('As recorded', 'Suono originale'),
    EnvelopePreset.short => _t('Short', 'Corto e secco'),
    EnvelopePreset.punch => _t('Punch', 'Più botta'),
    EnvelopePreset.soft => _t('Soft', 'Morbido'),
    EnvelopePreset.swell => _t('Swell', 'Entra piano'),
    EnvelopePreset.pluck => _t('Plucked', 'Pizzicato'),
  };
  static String envelopeTarget(EnvelopeTarget target) => switch (target) {
    EnvelopeTarget.volume => _t('Volume', 'Volume'),
    EnvelopeTarget.filter => _t('Filter', 'Filtro'),
    EnvelopeTarget.pitch => _t('Pitch', 'Intonazione'),
  };
  static String filterKind(FilterKind kind) => switch (kind) {
    FilterKind.off => _t('Off', 'Spento'),
    FilterKind.lowpass => _t('Removes highs', 'Toglie gli acuti'),
    FilterKind.highpass => _t('Removes lows', 'Toglie i bassi'),
  };
  static String get envelopeHint => _t(
    'Drag the three points, or use the controls below.',
    'Trascina i tre punti, oppure usa i comandi qui sotto.',
  );
  static String get releaseHint => _t(
    'This pad plays to the end, so its release is not heard. Tick “Plays while held” to use it.',
    'Questo pad suona fino in fondo, quindi il rilascio non si sente. Attiva «Suona finché lo '
        'tieni» per usarlo.',
  );
  static String get filterHint => _t(
    'A filter for this pad only. With Movement it opens or closes by itself at every hit.',
    'Un filtro solo per questo pad. Con Movimento si apre o si chiude da solo a ogni colpo.',
  );
  static String get cutoff => _t('Frequency', 'Frequenza');
  static String get resonance => _t('Resonance', 'Risonanza');
  static String get movement => _t('Movement', 'Movimento');
  static String get bendHint => _t(
    'The sound starts higher or lower and slides to its own note. At 0 it does not slide.',
    'Il suono parte più acuto o più grave e scivola fino alla sua nota. A 0 non scivola.',
  );
  static String get bendFrom =>
      _t('Starts from, in semitones', 'Parte da, in semitoni');
  static String get bendTime => _t('Arrives in', 'Arriva in');
  static String get searchGuide => _t('Search the guide', 'Cerca nella guida');
  static String get notInGuide => _t(
    'Nothing found. Try another word.',
    'Non trovo nulla. Prova con un\'altra parola.',
  );
  static String get locked => _t('Locked', 'Bloccato');

  static String get language => _t('Language', 'Lingua');
  static String languageName(String? code) => switch (code) {
    'it' => 'Italiano',
    'en' => 'English',
    _ => _t('Same as the device', 'Quella del dispositivo'),
  };

  static String get microphoneStart =>
      _t('Record from microphone', 'Registra dal microfono');
  static String get microphoneStop =>
      _t('Stop recording', 'Ferma la registrazione');
  static String get importAudio => _t('Import audio', 'Importa audio');
  static String get recover =>
      _t('Recover the last 25 seconds', 'Recupera gli ultimi 25 secondi');
  static String get closeInput => _t('Close input', "Chiudi l'ingresso");
  static String inputState(InputState state) => switch (state) {
    InputState.closed => _t('Input closed', 'Ingresso chiuso'),
    InputState.opening => _t('Opening the input…', "Apro l'ingresso…"),
    InputState.open => _t(
      'The input is open and listening. It closes when you leave this page.',
      "L'ingresso è aperto e sta ascoltando. Si chiude quando lasci questa pagina.",
    ),
  };
  static String get waitingForSound =>
      _t('Waiting for a sound…', 'Aspetto un suono…');
  static String get recordingNow => _t('Recording…', 'Sto registrando…');
  static String get skipSilence => _t(
    'Skip the silence before the sound',
    'Salta il silenzio prima del suono',
  );
  static String get waitForSound =>
      _t('Start when there is a sound', "Parti quando c'è un suono");
  static String get takeLength => _t('Length', 'Durata');
  static String takeBars(int bars) => switch (bars) {
    0 => _t('Until I stop', 'Finché non fermo'),
    1 => _t('1 bar', '1 battuta'),
    _ => _t('$bars bars', '$bars battute'),
  };
  static String get input => _t('Input', 'Ingresso');
  static String recordingName(int number) =>
      _t('Recording $number', 'Registrazione $number');
  static String get noSound => _t(
    'This pad is empty. Record something, import a file or pick a sound below.',
    'Questo pad è vuoto. Registra qualcosa, importa un file o scegli un suono qui sotto.',
  );

  static String get slice => _t('Slice', 'Taglia');
  static String get parts => _t('Parts', 'Parti');
  static String get sensitivity => _t('Sensitivity', 'Sensibilità');
  static String get clearCuts => _t('Remove cuts', 'Togli i tagli');
  static String get zoomIn => _t('Zoom in', 'Ingrandisci');
  static String get zoomOut => _t('Zoom out', 'Riduci');
  static String get showStart => _t('Look at the start', "Vedi l'inizio");
  static String get showEnd => _t('Look at the end', 'Vedi la fine');
  static String get showAll => _t('Show all', 'Vedi tutto');
  static String get zoomHint => _t(
    'Pinch the waveform with two fingers to zoom, drag it with one to move along. The strip '
        'below is the whole sound: the frame is the part you see.',
    "Allarga due dita sulla forma d'onda per ingrandire, trascinala con un dito per scorrere. La "
        'striscia sotto è il suono intero: il riquadro è la parte che vedi.',
  );
  static String get trimHint => _t(
    'Drag the red edges to keep only the part you want.',
    'Trascina i bordi rossi per tenere solo la parte che vuoi.',
  );
  static String get manualHint => _t(
    'Tap the waveform to place a cut. Tap a cut to remove it.',
    "Tocca la forma d'onda per mettere un taglio. Tocca un taglio per toglierlo.",
  );
  static String applySlices(int count) => _t(
    'Put $count slices on this group',
    'Metti $count fette su questo gruppo',
  );
  static String get liveCutStart => _t('Get ready', 'Preparati');
  static String get liveCutStop => _t('Finish', 'Fine');
  static String get liveCutHint => _t(
    'The first pad starts the sound. Each new pad you press while it plays cuts there and keeps '
        'the slice.',
    'Il primo pad fa partire il suono. Ogni nuovo pad che premi mentre suona taglia in quel punto '
        'e si tiene la fetta.',
  );
  static String get liveCutReady =>
      _t('Press a pad to start.', 'Premi un pad per partire.');
  static String liveCutRunning(int cuts) => _t(
    'Pads so far: $cuts. Press the next one.',
    'Pad finora: $cuts. Premi il prossimo.',
  );

  static String get library => _t('Sounds', 'Suoni');
  static String get search => _t('Search', 'Cerca');
  static String get allSounds => _t('All', 'Tutti');
  static String get ownSounds => _t('Mine', 'Miei');
  static String get builtInSounds => _t('Built in', 'Inclusi');
  static String get nothingFound =>
      _t('No sound with that name.', 'Nessun suono con questo nome.');
  static String get listen => _t('Listen', 'Ascolta');
  static String get useSound => _t('Use', 'Usa');

  static String get resample =>
      _t('Turn the loop into a sound', 'Metti il loop su un pad');
  static String get resampleHint => _t(
    'The loop plays twice and the second time is recorded, effects included, at the exact length. '
        'Then press the pad that should play it.',
    'Il loop suona due volte e la seconda viene registrata, effetti compresi, della durata esatta. '
        'Poi premi il pad che dovrà suonarlo.',
  );
  static String get resampleWhat => _t('Record', 'Registra');
  static String get resampleAll => _t('Everything', 'Tutto');
  static String get resampleStart => _t('Record the loop', 'Registra il loop');
  static String resampleRound(int round) => round == 1
      ? _t('Getting ready…', 'Mi preparo…')
      : _t('Recording…', 'Sto registrando…');
  static String placing(String name) => _t(
    '“$name” is ready: press the pad where you want it.',
    '«$name» è pronto: premi il pad dove lo vuoi.',
  );
  static String get later => _t('Not now', 'Non ora');
  static String get capture => _t('Record to file', 'Registra su file');
  static String get captureStop => _t('Stop and save', 'Ferma e salva');

  static String get backup => _t('Backup', 'Backup');
  static String get backupHint => _t(
    'Save everything makes one file with all your projects, sounds, kits and settings. Share '
        'project makes one with the open project only. Opening either adds to what is here and '
        'never deletes anything. Files from the web version work too.',
    'Salva tutto crea un solo file con tutti i tuoi progetti, suoni, kit e impostazioni. Condividi '
        'progetto ne crea uno con il solo progetto aperto. Aprire uno di questi file aggiunge a '
        "quello che c'è e non elimina mai nulla. Vanno bene anche i file della versione web.",
  );
  static String get saveEverything => _t('Save everything', 'Salva tutto');
  static String get shareProject => _t('Share project', 'Condividi progetto');
  static String get openFile => _t('Open a file', 'Apri un file');
  static String get working => _t('Working…', 'Un momento…');
  static List<String> restored(RestoreReport report) => [
    for (final (count, name) in [
      (report.projects, _t('Projects added', 'Progetti aggiunti')),
      (
        report.copies,
        _t(
          'Different here, both kept',
          'Diversi da quelli qui, tenuti entrambi',
        ),
      ),
      (report.sounds, _t('Sounds added', 'Suoni aggiunti')),
      (report.kits, _t('Kits added', 'Kit aggiunti')),
      (report.alreadyHere, _t('Already here', 'Erano già qui')),
      (
        report.unreadable,
        _t('Could not be read', 'Illeggibili, lasciati fuori'),
      ),
    ])
      if (count > 0) '$name: $count',
  ];

  static String get timing => _t('Timing', 'A tempo');
  static String get timingHint => _t(
    'If your notes land early or late, press the button and hit any pad in time with the clicks, '
        'eight times.',
    'Se le note finiscono in anticipo o in ritardo, premi il tasto e colpisci un pad qualsiasi a '
        'tempo con i click, otto volte.',
  );
  static String get calibrate =>
      _t('Play in time with the click', 'Suona a tempo con il click');
  static String calibrating(int hits, int needed) => hits == 0
      ? _t(
          'Listen, then join in on any pad…',
          'Ascolta, poi unisciti su un pad…',
        )
      : _t('$hits of $needed', '$hits di $needed');
  static String correction(int milliseconds) =>
      _t('Correction: $milliseconds ms', 'Correzione: $milliseconds ms');
  static String stickPosition(int x, int y) => _t(
    'Position now: $x from left to right, $y from bottom to top',
    'Posizione ora: $x da sinistra a destra, $y dal basso in alto',
  );
}
