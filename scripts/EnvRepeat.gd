extends Reference

# Horizon Classic: pictures that tile.
#
# Some environment surfaces use picture coordinates outside 0..1 (a floor tile index 3..4, a fire sprite sheet at 8.0, waves that repeat
# 18 times). The converted pictures were saved without the "repeat" flag, so the graphics card clamped them to the edge pixel: the surface
# showed one smeared stripe of the picture (the "glitched textures" in Mountain Study, the stray cards in Cascadia, water in Paradiso).
# This list was made by tools/uvgen (every bundled map, every surface whose coordinates leave 0..1 by more than 0.05). apply() turns the
# repeat flag on for the pictures of exactly those meshes, so every other picture keeps its clamped edges (no seams on atlases).

const NAMES = {
 "classic-home": [
  "rug_new_06"
 ],
 "abstraction": [
  "abstractfbxLineExtras_A_alphamatasset 2",
  "abstractfbxLineExtras_A_alphamatasset",
  "cacheandroidabstractfbxenv_low_geoskinopa 2",
  "abstractfbxLineExtras_B_alphamatasset",
  "abstractfbxsmokeTrails_B_alpha_dblsidedmatasset 6",
  "abstractfbxsmokeTrails_A_alpha_dblsidedmatasset 5",
  "abstractfbxLine_alpha_dblsidedmatasset 3",
  "abstractfbxsmokeTrails_A_alpha_dblsidedmatasset 4",
  "abstractfbxLine_alpha_dblsidedmatasset 2",
  "abstractfbxLine_alpha_dblsidedmatasset",
  "abstractfbxsmokeTrails_B_alpha_dblsidedmatasset 2",
  "abstractfbxsmokeTrails_B_alpha_dblsidedmatasset"
 ],
 "space-station": [
  "decals_workshop_01"
 ],
 "cascadia": [
  "OVE_ADH_20220722a_01fbxM_waterfall_sml_01_alphamatasset 5",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 40",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 39",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 37",
  "OVE_ADH_20220722a_01fbxM_terracotta_a_pbrmatasset 5",
  "OVE_ADH_20220722a_01fbxM_acrylic_b_pbr_alphamatasset 2",
  "OVE_ADH_20220722a_01fbxM_waterfall_sml_01_alphamatasset 4",
  "OVE_ADH_20220722a_01fbxM_waterfall_lrg_01_alphamatasset 2",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 32",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 29",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 28",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 27",
  "OVE_ADH_20220722a_01fbxM_fire_a_01_alpha_dblSidedmatasset 3",
  "OVE_ADH_20220722a_01fbxM_terracotta_a_pbrmatasset 4",
  "OVE_ADH_20220722a_01fbxM_Udim20matasset",
  "OVE_ADH_20220722a_01fbxM_waterfall_sml_01_alphamatasset 3",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 20",
  "OVE_ADH_20220722a_01fbxM_waterfall_sml_01_alphamatasset 2",
  "OVE_ADH_20220722a_01fbxM_acrylic_b_pbr_alphamatasset",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 18",
  "OVE_ADH_20220722a_01fbxM_solid_a_pbrmatasset 2",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 16",
  "OVE_ADH_20220722a_01fbxM_waterfall_sml_01_alphamatasset",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 13",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 12",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 11",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 10",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 9",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 8",
  "OVE_ADH_20220722a_01fbxM_terracotta_a_pbrmatasset 3",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 7",
  "OVE_ADH_20220722a_01fbxM_waterfall_lrg_01_alphamatasset",
  "OVE_ADH_20220722a_01fbxM_copper_a_pbrmatasset 4",
  "OVE_ADH_20220722a_01fbxM_terracotta_a_pbrmatasset",
  "OVE_ADH_20220722a_01fbxM_fire_a_01_alpha_dblSidedmatasset 2",
  "OVE_ADH_20220722a_01fbxM_fire_a_01_alpha_dblSidedmatasset"
 ],
 "polar-village": [
  "winterwonderlandfbxM_1005matasset 2",
  "cacheandroidwinterwonderlandfbxbanners2_piece2skinopa",
  "cacheandroidwinterwonderlandfbxbanners2_piece1skinopa",
  "cacheandroidwinterwonderlandfbxbanners2_piece0skinopa",
  "winterwonderlandfbxlambert9matasset",
  "cacheandroidwinterwonderlandfbxbanners2_piece3skinopa",
  "winterwonderlandfbxM_1005matasset"
 ],
 "paradiso": [
  "treehouse_worldfbxocean_waves_alpha_topmatasset",
  "treehouse_worldfbxocean_waves_alpha_bottommatasset"
 ],
 "futurescape": [
  "mqgsfbxconeColumnInterior_alphamatasset"
 ],
 "blue-hill-gold-mine": [
  "VE_WESTERN_20231030a_01fbxgeneralStore_04_mtlmatasset",
  "VE_WESTERN_20231030a_01fbxdust_03_alphamatasset 3",
  "VE_WESTERN_20231030a_01fbxM_fire_a_01_alpha_dblSidedmatasset 3",
  "VE_WESTERN_20231030a_01fbxdust_02_alphamatasset 3",
  "VE_WESTERN_20231030a_01fbxdust_02_alphamatasset 2",
  "VE_WESTERN_20231030a_01fbxdust_03_alphamatasset 2",
  "VE_WESTERN_20231030a_01fbxfog_02_alphamatasset",
  "VE_WESTERN_20231030a_01fbxsmoke_BlacksmithSmall_alphamatasset",
  "VE_WESTERN_20231030a_01fbxM_fire_a_01_alpha_dblSidedmatasset 2",
  "VE_WESTERN_20231030a_01fbxdust_02_alphamatasset",
  "VE_WESTERN_20231030a_01fbxdust_03_alphamatasset",
  "VE_WESTERN_20231030a_01fbxM_fire_a_01_alpha_dblSidedmatasset",
  "VE_WESTERN_20231030a_01fbxtownHall_01_mtlmatasset",
  "VE_WESTERN_20231030a_01fbxsmoke_GeneralStore_alphamatasset"
 ],
 "mountain-study": [
  "modelMountainStudy_v04fbxfloor_rgb_matmatasset",
  "modelMountainStudy_v04fbxfar_interior_rgb_matmatasset",
  "modelMountainStudy_v04fbxprops_dblsided_matmatasset 2",
  "modelMountainStudy_v04fbxfloor_rgb_mat1matasset",
  "modelMountainStudy_v04fbxprops_dblsided_matmatasset"
 ]
}

static func apply(root: Node, id: String) -> int:
	if not NAMES.has(id):
		return 0
	var want = {}
	for n in NAMES[id]:
		want[n] = true
	var done = {}
	_walk(root, want, done)
	return done.size()

static func _walk(n: Node, want: Dictionary, done: Dictionary):
	if n is MeshInstance and want.has(str(n.name)) and n.mesh != null:
		for i in range(n.mesh.get_surface_count()):
			var m = n.get_surface_material(i)
			if m == null:
				m = n.mesh.surface_get_material(i)
			if m is SpatialMaterial and m.albedo_texture != null:
				var t = m.albedo_texture
				if not done.has(t):
					t.flags = t.flags | Texture.FLAG_REPEAT
					done[t] = true
	for c in n.get_children():
		_walk(c, want, done)
