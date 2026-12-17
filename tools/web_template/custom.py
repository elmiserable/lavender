# Build options for our own smaller web engine (export template).
# The stock Godot web engine includes 3D, video, networking, XR and more,
# which this 2D game never uses. Leaving them out makes the download much
# smaller, so the game starts faster on phones.
# Used by .github/workflows/build.yml (job "web-template").

platform = "web"
target = "template_release"
threads = "no"            # GitHub Pages can't send the headers threads need
optimize = "size_extra"
lto = "full"
debug_symbols = "no"
disable_3d = "yes"
vulkan = "no"
openxr = "no"
deprecated = "yes"
# Leaves out big editor-style UI (rich text, trees, text editors, file
# dialogs, color pickers). The game draws its own UI.
disable_advanced_gui = "yes"

# Keep: gdscript, 2D physics, freetype + simple text server (UI text),
# webp (our imported textures), svg (default UI theme icons), navigation_2d
# (TileMapLayer errors on every cell without it).
module_text_server_adv_enabled = "no"
module_text_server_fb_enabled = "yes"

# Everything below is not used by the game.
module_astcenc_enabled = "no"
module_basis_universal_enabled = "no"
module_bcdec_enabled = "no"
module_betsy_enabled = "no"
module_bmp_enabled = "no"
module_camera_enabled = "no"
module_csg_enabled = "no"
module_cvtt_enabled = "no"
module_dds_enabled = "no"
module_enet_enabled = "no"
module_etcpak_enabled = "no"
module_fbx_enabled = "no"
module_glslang_enabled = "no"
module_gltf_enabled = "no"
module_godot_physics_3d_enabled = "no"
module_gridmap_enabled = "no"
module_hdr_enabled = "no"
module_interactive_music_enabled = "no"
module_jolt_physics_enabled = "no"
module_jpg_enabled = "no"
module_jsonrpc_enabled = "no"
module_ktx_enabled = "no"
module_lightmapper_rd_enabled = "no"
module_mbedtls_enabled = "no"
module_meshoptimizer_enabled = "no"
module_mobile_vr_enabled = "no"
module_mp3_enabled = "no"
module_noise_enabled = "no"
module_msdfgen_enabled = "no"
module_multiplayer_enabled = "no"
module_navigation_3d_enabled = "no"
module_objectdb_profiler_enabled = "no"
module_ogg_enabled = "no"
module_openxr_enabled = "no"
module_raycast_enabled = "no"
module_regex_enabled = "no"
module_tga_enabled = "no"
module_theora_enabled = "no"
module_tinyexr_enabled = "no"
module_upnp_enabled = "no"
module_vhacd_enabled = "no"
module_vorbis_enabled = "no"
module_webrtc_enabled = "no"
module_websocket_enabled = "no"
module_webxr_enabled = "no"
module_xatlas_unwrap_enabled = "no"
module_zip_enabled = "no"
