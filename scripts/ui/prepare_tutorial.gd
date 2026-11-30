class_name PrepareTutorial
extends Tutorial

var view: PrepareScreen
var phase: PreparePhase


func _init(p_screen: PrepareScreen) -> void:
	super(p_screen)
	view = p_screen


func _ready() -> void:
	super()
	phase = view.phase
	watch_dialogs([view.result_dialog, view.confirm_dialog])
	_add_hints()


func run_script() -> void:
	await read(view.step_bar, "Prepare",
			("Round 1 is over. Between rounds your group turns what it gathered into posters for the next "
			+ "round. There are no turns or AP here: take your time.\n\n"
			+ "It goes in three steps, in this bar: Briefing, Ideas & Means, Design & Print."))

	await read([view.money_label, view.info_label, view.people_label, view.labour_label], "What you bring",
			("[b]Money[/b] buys paper, glue and better means. [b]Info[/b] develops ideas. [b]People[/b] do the "
			+ "printing: with what you have now, each member prints %d copies. That is your [b]Labour[/b].") % [
			Game.run.means()["copies"]])

	if phase.event_pending():
		await read(view.briefing_page.get_node("EventPanelBox"), "A decision",
				("Every Prepare phase opens with a decision about what your group does. Each card says what it "
				+ "costs, what happens now, and what comes of it later. Some take members' labour, and they "
				+ "print nothing this time.\n\n"
				+ "Pick a card, then Choose."))
		await until(func() -> bool: return not phase.event_pending())
		await ask(view.next_button, "On to the print shop", "Decided. Steps 2 and 3 are open now.",
				func() -> bool: return view.step != PrepareScreen.Step.BRIEFING)
	hints_on()


func finish() -> void:
	await read(null, "That is one round",
			("A full game has %d rounds, each a Propagate phase and a Prepare phase. It ends when anger fills up: "
			+ "a revolution if consciousness is at %d or more, crushed if it is not. It also ends if your stealth "
			+ "runs out or a patrol arrests you, and it fizzles out if anger never fills up in %d rounds.\n\n"
			+ "Start a real game with NEW GAME. There you choose where you were born, which decides where you "
			+ "start, what you have, and how closely you are watched.") % [
			Balance.ROUNDS, roundi(Balance.CONSCIOUSNESS_TO_WIN), Balance.ROUNDS], "Main menu", {"last": true})
	Game.to_main_menu()


func _add_hints() -> void:
	hint(func() -> bool: return view.step == PrepareScreen.Step.IDEAS, func() -> void:
		await read(view.ideas_page.get_node("IdeasPanel"), "Ideas",
				("Talking gave you info (%d now). Here it develops ideas: each one a perk, drawn at random, that "
				+ "you put on a print run in step 3. The list above says what each kind does.") % [Game.run.info])
		await read(view.ideas_page.get_node("MeansPanel"), "Means of production",
				("How you print. Better means print more copies per member, and the print comes out closer to "
				+ "your design. An upgrade costs money and lasts the whole game.")))

	hint(func() -> bool: return view.step == PrepareScreen.Step.DESIGN, func() -> void:
		await read(view.design_page.get_node("MessagePanel"), "Message",
				("Every poster starts from a message. It sets the base consciousness, anger and visibility "
				+ "(C, A, V). Choices in later decisions unlock more messages."))
		await read(view.design_page.get_node("DesignPanel"), "Design",
				("The sliders push consciousness or anger past the message's base, but every point you add raises "
				+ "visibility. Anger below zero calms people down instead.\n\n"
				+ "The format scales everything: a Banner is strong, costly and seen from afar, a Leaflet the "
				+ "opposite. An idea from step 2 goes on here too. The preview shows what one copy will do."))
		await read(view.design_page.get_node("Side/PrintPanel"), "Print",
				("Strong glue keeps posters up longer. Every copy costs money and one copy of labour. The numbers "
				+ "are rolled once for the whole print run, so every copy comes out the same, close to the preview."))
		await read(view.next_button, "When you are done",
				("Print what your money and labour allow; the posters in hand are what you take into the next "
				+ "round. Then finish the tutorial.")))
