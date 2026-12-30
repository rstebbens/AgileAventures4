extends RefCounted

# Debug fixtures only. The normal game never calls these.
static func apply(game: Node, config: Dictionary) -> void:
	if not OS.is_debug_build() or int(config["chapter"]) == 0:
		return
	var chapter = game.chapter
	chapter.decide(str(config["priority"]))
	chapter.factory_failure_completed()
	chapter.investigation_agreed()
	game.dialogue.close()
	chapter._visit_factory_independently()
	var warehouse_start := int(config["chapter"]) == 2
	var chapter_four_start := int(config["chapter"]) == 4
	var finance_start := int(config["chapter"]) == 3 or chapter_four_start
	match 3 if warehouse_start or finance_start else int(config["checkpoint"]):
		1:
			if game.objects.has("Kevin"):
				game.dave.position = game.objects["Kevin"]
				chapter.chapter_two.interact("Kevin")
		2:
			game.state.progress.chapter_02_decided = true
			game.state.production.initial_qa_accepted = int(config["accepted"])
			chapter._return_from_factory()
		3:
			game.state.progress.chapter_02_decided = true
			game.state.production.initial_qa_accepted = int(config["accepted"])
			game.state.complete_qa()
			chapter._restore_boardroom()
			chapter.chapter_two.closing()
			if finance_start:
				game.dialogue.close()
				chapter.continue_after_dialogue("chapter_02_end")
				game.departments.interact("FinanceExit")
			if chapter_four_start:
				game.chapter_03.finance.reveal_report()
				game.chapter_03.finance.interact("ReturnsReport")
				game.dialogue.close()
				game.state.equip_item("returns_report")
				game.departments.interact("BoardroomExit")
				if game.state.handover_returns_report():
					game.state.advance_production_day("report_handover")
					game.dave.sync_equipment(game.state.inventory.equipped_item)
			if warehouse_start:
				game.dialogue.close()
				chapter.continue_after_dialogue("chapter_02_end")
				game.departments.interact("WarehouseExit")
				var selection := int(config.get("warehouse", 0))
				if selection >= 1 and selection <= 5:
					var key: String = ["A", "A", "B", "B", "C"][selection - 1]
					var effect: Dictionary = game.chapter_03.warehouse.data["branches"][key]["effect"]
					if game.state.commit_warehouse(key, effect):
						if selection in [2, 4, 5]:
							while game.state.warehouse_busy():
								game.state.advance_production_day()

				if selection >= 6 and selection <= 11:
					var pair: String = ["AB", "AC", "BA", "BC", "CA", "CB"][selection - 6]
					for key in [pair.substr(0, 1), pair.substr(1, 1)]:
						var effect: Dictionary = game.chapter_03.warehouse.data["branches"][key]["effect"]
						if game.state.commit_warehouse(key, effect):
							while game.state.warehouse_busy():
								game.state.advance_production_day()
						game.chapter_03.layout.refresh(game.active_room, game.state)
					game.state.collect_item("scanner", "Scanner")
