extends Node3D

## Haupteinstiegspunkt von 'Öko-Diorama 3D: Lebensräume entdecken'.
## Verbindet SimulationManager, DioramaScene und UIManager.

var sim: SimulationManager
var diorama: DioramaScene
var ui: UIManager


func _ready() -> void:
	sim = SimulationManager.new()
	sim.name = "SimulationManager"
	add_child(sim)

	diorama = DioramaScene.new()
	diorama.name = "DioramaScene"
	add_child(diorama)
	diorama.bind_simulation(sim)

	ui = UIManager.new()
	ui.name = "UIManager"
	add_child(ui)
	ui.bind_simulation(sim)

	ui.habitat_selected.connect(_on_habitat_selected)
	ui.species_focus_requested.connect(_on_species_focus_requested)
	diorama.agent_selected.connect(_on_agent_selected)

	# Hintergrund-Vorschau: Wiese direkt im 3D-Hintergrund laden (pausiert)
	var preview := HabitatData.load_habitat("wiese")
	if not preview.is_empty():
		sim.load_habitat(preview, {})
		diorama.build_for_habitat(preview)


func _on_habitat_selected(habitat_id: String, challenge_data: Dictionary) -> void:
	var hab := HabitatData.load_habitat(habitat_id)
	if hab.is_empty():
		return
	sim.load_habitat(hab, challenge_data)
	diorama.build_for_habitat(hab)
	ui.on_habitat_loaded()

	var amb := str(hab.get("ambient_audio", ""))
	AudioMgr.play_ambient(amb)

	sim.is_running = true
	ui._sync_play_button()


func _on_agent_selected(agent: Agent3D) -> void:
	ui.show_species_card(agent)


func _on_species_focus_requested(species_id: String) -> void:
	diorama.select_species_by_id(species_id)
