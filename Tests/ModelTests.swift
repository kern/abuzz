import Foundation

@MainActor func testModel() async {
    let soundbar = PretendSpeakers.soundbar, headphones = PretendSpeakers.headphones

    /// Gives each test its own settings, speakers and player.
    func with(_ body: (AbuzzModel, PretendSpeakers, PretendPlayer, UserDefaults) -> Void) {
        let suite = "io.kern.abuzz.tests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let speakers = PretendSpeakers(), player = PretendPlayer()
        body(AbuzzModel(defaults: defaults, source: speakers, player: player, observes: false), speakers, player, defaults)
        defaults.removePersistentDomain(forName: suite)
    }

    with { model, _, player, _ in
        check(model.isOn && model.state == .needsSpeaker && player.events.isEmpty, "first launch: silent until speakers are chosen")
        check(model.level == -35 && model.current == soundbar, "first launch: default level, and shows the current output")
        model.chosen = soundbar.uid
        check(model.isPlaying && player.events == [.start(soundbar)], "choosing: starts the tone")
        for _ in 0..<5 { model.update() }
        check(player.events == [.start(soundbar)], "choosing: checking again doesn't restart it")
        model.chosen = ""
        check(!model.isPlaying && model.state == .needsSpeaker, "choosing: none stops the tone")
    }

    with { model, speakers, player, _ in
        model.chosen = soundbar.uid
        speakers.currentID = headphones.id
        model.update()
        check(!model.isPlaying && model.state == .otherOutput, "output: stops when sound goes elsewhere")
        check(player.events.last == .cut, "output: stops at once, without a fade")
        speakers.currentID = soundbar.id
        model.update()
        check(model.isPlaying && player.speaker == soundbar, "output: resumes when it comes back")
        speakers.currentID = nil
        model.update()
        check(!model.isPlaying, "output: stops when there is none")
    }

    with { model, speakers, player, _ in
        model.chosen = soundbar.uid
        speakers.connect(headphones)
        model.update()
        check(!model.isPlaying && model.state == .disconnected, "unplugged: stops")
        check(model.chosenName == "Soundbar", "unplugged: still shows the name")
        let back = Speaker(id: 99, uid: soundbar.uid, name: "Renamed", sampleRate: 96_000, channels: 2)
        speakers.connect(back, headphones)
        model.update()
        check(model.isPlaying && player.speaker == back, "reconnected: recognized with a new device number and name")
        speakers.connect(Speaker(id: 30, uid: "other", name: soundbar.name, sampleRate: 48_000, channels: 2))
        model.update()
        check(!model.isPlaying, "reconnected: a different speaker with the same name doesn't count")
    }

    with { model, _, player, _ in
        model.chosen = soundbar.uid
        model.toggle()
        check(!model.isPlaying && model.state == .off && player.events.last == .fadeOut, "click: turns off with a fade")
        model.update()
        check(!model.isPlaying, "click: stays off")
        model.toggle()
        check(model.isPlaying, "click: turns back on")
    }

    with { model, speakers, _, _ in
        model.chosen = soundbar.uid
        model.setAsleep(true)
        model.update()
        check(!model.isPlaying && model.state == .asleep, "sleep: stops")
        speakers.currentID = headphones.id
        model.setAsleep(false)
        check(!model.isPlaying, "wake: checks the output before resuming")
        speakers.currentID = soundbar.id
        model.update()
        check(model.isPlaying, "wake: resumes")
    }

    with { model, speakers, player, _ in
        model.chosen = soundbar.uid
        model.level = -30
        check(player.events == [.start(soundbar), .level(-30)], "level: changes without restarting")
        let newFormat = Speaker(id: soundbar.id, uid: soundbar.uid, name: soundbar.name, sampleRate: 96_000, channels: 2)
        speakers.connect(newFormat)
        model.update()
        check(player.events.last == .start(newFormat), "format: restarts when the sample rate changes")
    }

    with { model, speakers, player, _ in
        player.fails = true
        model.chosen = soundbar.uid
        check(!model.isPlaying && model.message != nil, "failure: explained")
        player.fails = false
        model.update()
        check(model.isPlaying && model.message == nil, "failure: retried, and the message clears")
        speakers.currentID = headphones.id
        model.update()
        player.fails = true
        speakers.currentID = soundbar.id
        model.update()
        model.toggle()
        check(model.message == nil, "failure: the message clears when turned off")
    }

    with { model, speakers, player, defaults in
        model.chosen = soundbar.uid
        model.level = -32
        model.prepareToQuit()
        check(player.events.last == .fadeOut && !model.isPlaying, "quit: fades out")
        model.update()
        check(player.speaker == nil, "quit: doesn't start again")

        let next = PretendPlayer()
        var relaunched = AbuzzModel(defaults: defaults, source: speakers, player: next, observes: false)
        check(relaunched.isPlaying && next.level == -32, "relaunch: starts by itself with the saved settings")
        relaunched.toggle()
        speakers.connect(headphones)
        relaunched = AbuzzModel(defaults: defaults, source: speakers, player: PretendPlayer(), observes: false)
        check(!relaunched.isOn && relaunched.chosenName == "Soundbar", "relaunch: remembers being off, and the speaker's name")
        defaults.set(5, forKey: "level")
        relaunched = AbuzzModel(defaults: defaults, source: speakers, player: PretendPlayer(), observes: false)
        check(relaunched.level == -35, "relaunch: ignores a level that's out of range")
    }
}
