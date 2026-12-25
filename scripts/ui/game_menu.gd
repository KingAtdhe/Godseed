class_name GameMenu
extends RefCounted
## The one menu behind the cog, the same over the world map and the city: what is not needed every minute as a row of medals
## (`places`: [name, picture, what it does, badge text, badge is a claim]), then Resume, Settings, Save, Save and exit.
## `host` gives `_modal`, `_show_toast`, `_blockers`. Names Game: scenes only.


static func open(host: Node, places: Array) -> VBoxContainer:
	var box: VBoxContainer = host._modal("Menu", 860, "season")
	UiKit.close_x(box.get_child(0).get_child(-1), func(): UiKit.close_modal(box))
	if not places.is_empty():
		var flow := HFlowContainer.new()
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 12)
		flow.custom_minimum_size = Vector2(760, 0)
		box.add_child(flow)
		for p in places:
			var m := Hud.medal(flow, p[0], p[1], func():
				UiKit.close_modal(box)
				(p[2] as Callable).call(), 96.0, "medal", 142.0)
			if p.size() > 3 and p[3] != "":
				(func(): if is_instance_valid(m): Hud.badge(m, p[3], p.size() > 4 and p[4])).call_deferred()
		UiSkin.rule(box)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	UiKit.button(grid, "Resume", func(): UiKit.close_modal(box), 370, 78)
	UiKit.button(grid, "Settings", func():
		UiKit.close_modal(box)
		host._blockers.append(UiKit.settings_modal(host._modal_parent).get_meta("backdrop")), 370, 78)
	UiKit.button(grid, "Save", func():
		Game.save_game()
		UiKit.close_modal(box)
		SfxBus.play("research")
		host._show_toast("Realm saved."), 370, 78)
	UiKit.button(grid, "Save and exit", func():
		Game.save_game()
		Notify.deliver(Game)
		Game.playing = false
		Veil.go(host.get_tree(), "res://scenes/ui/Title.tscn"), 370, 78)
	for b in grid.get_children():
		b.set_meta("fit_w", 370.0)
	return box
