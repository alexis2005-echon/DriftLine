class_name GameDialog
extends CanvasLayer
## The window over a screen that waits for an answer: upgrade, buy, reward, not enough money, repair and tyres. Only one
## is open at a time and the rest wait in line; none opens while a race is up (hold). Same frame as ConfirmPrompt.
## Open one with upgrade(), buy(), reward(), funds() or repair(). Android back means the safe choice (close_top()).

signal closed(accepted: bool)

const WIDTH := 1400.0
const PICTURE := Vector2(480, 300)
const FILL_S := 0.6

static var current: GameDialog
static var on_go_race: Callable          # set by main.gd: opens the story map on an event id
static var _queue: Array[Dictionary] = []
static var _held := 0            # races, films and story cards that are up
static var _level := 0           # the driver level when the first of them began

var spec: Dictionary = {}
var _title: Label
var _bars: Array = []                    # [bar, share after]
var _buttons: HBoxContainer
var _done := false


## spec: kind, title, sub, car (id), bars [[label, before, after]] on a 0..100 scale, rows [[name, value]], lines [String], cards [[value, caption]],
## yes, no, on_yes, on_no, done (title once on_yes returned true), back_cancels (Android Back runs neither). build(column): the caller fills the window itself.
static func open(new_spec: Dictionary) -> void:
	_queue.append(new_spec)
	_next()


static func upgrade(title: String, car_id: int, sub: String, stat: String, before: float, after: float, pr_before: int, pr_after: int, yes: String, on_yes: Callable, note := "") -> void:
	var lines: Array[String] = ["PR %d → %d" % [pr_before, pr_after]]
	if note != "":
		lines.append(note)
	open({"kind": "upgrade", "title": title, "car": car_id, "sub": sub, "bars": [] if stat == "" else [[stat, before, after]], "lines": lines,
		"yes": yes, "no": "Not now", "on_yes": on_yes, "done": "Fitted!"})


## A purchase: what it costs, with the money before and after. car_id < 0: no picture.
static func buy(title: String, car_id: int, sub: String, cur: String, price: int, on_yes: Callable) -> void:
	var have := GameState.profile.wallet.balance(cur)
	open({"kind": "buy", "title": title, "car": car_id, "sub": sub, "rows": [["Price", money(cur, price)], ["You have", money(cur, have)], ["Left after", money(cur, have - price)]],
		"yes": "Buy %s" % money(cur, price), "no": "Not now", "on_yes": on_yes})


## cards: [[value, caption]] shown as reward cards; hero: a big number over them. "Take all" drops every reward still in line.
static func reward(title: String, cards: Array, hero: String = "") -> void:
	open({"kind": "reward", "title": title, "cards": cards, "hero": hero, "yes": "Take all"})


## Not enough money for something: what is missing, and the race that pays best (Campaign.best_paying).
static func funds(cur: String, need: int) -> void:
	var lines: Array[String] = ["You are %s short." % money(cur, need)]
	var best := Campaign.best_paying(GameState.profile, Config.economy)
	if not best.is_empty():
		lines.append("Best pay now: %s %s, about %s DD for a win." % [best.id, best.title, UiWidgets._num(best.dd)])
	if cur == "gold":
		lines.append("Gold comes from level milestones and the daily reward.")
	var spec_ := {"kind": "funds", "title": "Not enough money", "lines": lines, "yes": "Go race", "no": "Close"}
	spec_["on_yes"] = func() -> bool:
		if on_go_race.is_valid():
			on_go_race.call(str(best.get("id", "")))
		return false
	open(spec_)


## A damaged car or a worn tyre set before a race. Every answer goes on: on_repair fixes first, on_race drives as it is.
static func repair(car_id: int, title: String, text: String, cost_dd: int, on_repair: Callable, on_race: Callable) -> void:
	open({"kind": "repair", "title": title, "car": car_id, "lines": [text], "yes": "Repair %s" % money("dd", cost_dd), "no": "Race anyway",
		"on_yes": on_repair, "on_no": on_race, "back_cancels": true})


static func money(cur: String, amount: int) -> String:
	return "%s %s" % [UiWidgets._num(amount), "DD" if cur == "dd" else "Gold"]


## A race, a film or a story card holds the line; letting go of the last one opens what waited, with a reward for
## every driver level won in between.
static func hold(on: bool) -> void:
	if on:
		if _held == 0:
			_level = GameState.profile.level
		_held += 1
		return
	if _held == 0:
		return
	_held -= 1
	if _held == 0:
		for l in range(_level + 1, GameState.profile.level + 1):
			level_up(l)
		_next()


static func level_up(level: int) -> void:
	var rw := Economy.level_reward(level, Config.economy)
	var cards: Array = []
	if rw.dd > 0:
		cards.append(["+%s DD" % UiWidgets._num(rw.dd), "Drift Dollars"])
	if rw.packages > 0:
		cards.append(["+%d" % rw.packages, "Parts package"])
	if rw.gold > 0:
		cards.append(["+%d Gold" % rw.gold, "Milestone"])
	if rw.tickets > 0:
		cards.append(["+%d" % rw.tickets, "Roulette ticket"])
	for tier: String in Config.tiers.get("order", []):
		if Config.tier_unlock_level(tier) == level:
			cards.append(["Tier %s" % tier, "New cars"])
	reward("Level up", cards, str(level))


## Android back. False when no dialog is open.
static func close_top() -> bool:
	if current == null:
		return false
	if current.spec.get("back_cancels", false):   # "Race anyway" must be tapped: Back leaves the race unstarted
		current.cancel()
	else:
		current.close(false)
	return true


## Forgets every dialog, open or waiting.
static func clear() -> void:
	_queue.clear()
	_held = 0
	if is_instance_valid(current):
		current.queue_free()
	current = null


static func waiting() -> int:
	return _queue.size()


static func _next() -> void:
	if current != null or _held > 0 or _queue.is_empty() or ConfirmPrompt.current != null:
		return
	var d := GameDialog.new()
	d.spec = _queue.pop_front()
	current = d
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(d)


func _init() -> void:
	layer = 59   # under ConfirmPrompt
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	name = "GameDialog"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = UiTheme.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	if str(spec.kind) == "reward":   # a tap beside the window goes to the next reward
		root.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed:
				close(false))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := UiWidgets.panel()
	panel.name = "Window"
	panel.theme_type_variation = &"DialogPanel"
	panel.custom_minimum_size.x = WIDTH
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 28)
	panel.add_child(col)
	_title = UiWidgets.label(str(spec.title), 48, &"Heading")
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	if str(spec.get("hero", "")) != "":
		var hero := UiWidgets.label(str(spec.hero), 96, &"Hero")
		hero.name = "Hero"
		hero.add_theme_font_size_override("font_size", UiTheme.fs_hero())
		hero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(hero)
	if spec.has("build"):
		(spec.build as Callable).call(col)
	var body := HBoxContainer.new()
	body.visible = not spec.has("build")
	body.add_theme_constant_override("separation", 40)
	col.add_child(body)
	if int(spec.get("car", -1)) >= 0:
		var pic := ArtCard.car_picture(Config.car(int(spec.car)))
		pic.custom_minimum_size = PICTURE
		body.add_child(pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 20)
	body.add_child(words)
	if str(spec.get("sub", "")) != "":
		words.add_child(_line(str(spec.sub), &"Bold"))
	for b: Array in spec.get("bars", []):
		words.add_child(_bar_row(str(b[0]), float(b[1]), float(b[2])))
	for r: Array in spec.get("rows", []):
		var line := HBoxContainer.new()
		words.add_child(line)
		var what := UiWidgets.label(str(r[0]), 34)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		var value := UiWidgets.label(str(r[1]), 42, &"Heading")
		value.name = "Value_%s" % str(r[0]).replace(" ", "")
		line.add_child(value)
	for l: String in spec.get("lines", []):
		words.add_child(_line(l, &""))
	var cards: Array = spec.get("cards", [])
	if not cards.is_empty():
		var flow := HFlowContainer.new()
		flow.name = "Cards"
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", 16)
		flow.add_theme_constant_override("v_separation", 16)
		for c: Array in cards:
			flow.add_child(UiWidgets.reward_card(str(c[0]), str(c[1])))
		words.add_child(flow)
	if str(spec.kind) == "reward":
		var left := _queue.filter(func(s: Dictionary) -> bool: return s.kind == "reward").size()
		if left > 0:
			var more := _line("%d more reward%s after this one" % [left, "" if left == 1 else "s"], &"Muted")
			more.name = "More"
			col.add_child(more)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 24)
	col.add_child(_buttons)
	if spec.has("no"):
		_button("No", str(spec.no), "secondary", func() -> void: close(false))
	if spec.has("yes"):
		_button("Yes", str(spec.yes), "primary", _on_yes)
	root.theme = UiTheme.get_theme()
	UiTheme.finalize(root)


func _line(text: String, variation: StringName) -> Label:
	var l := UiWidgets.label(text, 32, variation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## "Braking [bar] 38 → 46": the bar stands at the value before and fills once the purchase is made.
func _bar_row(stat: String, before: float, after: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.add_child(UiWidgets.label(stat, 32, &"Muted"))
	var bar := UiWidgets.bar(before / 100.0, UiTheme.OK, 28)
	bar.name = "Bar"
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	_bars.append([bar, clampf(after / 100.0, 0.0, 1.0)])
	row.add_child(UiWidgets.label("%d → %d" % [int(before), int(after)], 32, &"Bold"))
	return row


func _button(node_name: String, text: String, kind: String, on: Callable) -> void:
	var b := UiWidgets.button(text, kind, UiTheme.BTN_PRIMARY, 40)
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on)
	_buttons.add_child(b)


func _on_yes() -> void:
	if _done:
		close(true)
		return
	if str(spec.kind) == "reward":
		_queue.assign(_queue.filter(func(s: Dictionary) -> bool: return s.kind != "reward"))
		close(true)
		return
	var on_yes: Callable = spec.get("on_yes", Callable())
	if spec.has("done"):   # the screen under the window has changed, the window stays to say so
		if on_yes.is_valid() and on_yes.call() == true:
			_show_done()
		else:
			close(false)
		return
	close(true)
	if on_yes.is_valid():
		on_yes.call()


func _show_done() -> void:
	_done = true
	_title.text = str(spec.done)
	for ch in _buttons.get_children():
		_buttons.remove_child(ch)
		ch.queue_free()
	_button("Yes", "OK", "primary", _on_yes)
	UiTheme.finalize(_buttons)
	for b: Array in _bars:
		if UiTheme.reduced_motion:
			(b[0] as ProgressBar).value = b[1]
		else:
			(b[0] as ProgressBar).create_tween().tween_property(b[0], "value", float(b[1]), FILL_S)
	AudioManager.sfx("coin")
	Haptics.pulse("reward")


## Closes without answering: neither yes nor no runs.
func cancel() -> void:
	if current != self:
		return
	current = null
	queue_free()
	closed.emit(false)
	_next()


func close(accepted: bool) -> void:
	if current != self:
		return
	current = null
	queue_free()
	closed.emit(accepted)
	if not accepted:
		var on_no: Callable = spec.get("on_no", Callable())
		if on_no.is_valid():
			on_no.call()
	_next()


func _exit_tree() -> void:
	if current == self:
		current = null
