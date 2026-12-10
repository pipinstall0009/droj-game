class_name TestAnimationLibraryBuilder
extends GdUnitTestSuite
## Модульные тесты программной библиотеки анимаций (ProceduralAnimationLibrary) и скелетного рига (SkeletonIkRigBuilder).


func test_procedural_animation_library_has_all_combat_clips() -> void:
	var lib: AnimationLibrary = ProceduralAnimationLibrary.build_biped_library()
	var expected: Array[StringName] = [
		&"idle", &"walk", &"run", &"dash",
		&"attack_1", &"attack_2", &"attack_3",
		&"guard", &"parry_riposte", &"hit_react", &"death"
	]
	for clip: StringName in expected:
		assert_bool(lib.has_animation(clip)).is_true()
		var anim: Animation = lib.get_animation(clip)
		assert_bool(anim.length > 0.0).is_true()


func test_skeleton_ik_rig_builder_creates_humanoid_bones() -> void:
	var res: Dictionary[String, Variant] = SkeletonIkRigBuilder.build_humanoid_skeleton()
	var skel: Skeleton3D = res["skeleton"] as Skeleton3D
	assert_object(skel).is_not_null()
	assert_int(int(res["bone_count"])).is_equal(9)
	skel.free()
