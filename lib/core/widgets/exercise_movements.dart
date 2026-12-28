/// Which exercises move in 3D, and which movement they show (DECISIONS 393).
/// An exercise that is not here keeps its two photos. The same list, by name, is in
/// `docs/ontwerp/ronde19/bron/oefeningen.json`.
const Map<String, String> kExerciseFigures = {
  // Barbell Squat
  '4ccd959a-eb77-57f5-81d1-6e7d73a2859c': 'squat',
  // Barbell Bench Press - Medium Grip
  '06b653cb-e0ed-597f-9b1a-d7a95fe355e3': 'bench',
  // Barbell Deadlift
  'da95aabe-f02f-5c8e-9c9e-892db5da3379': 'deadlift',
  // Romanian Deadlift
  'edb70cb5-0129-51b7-aa71-8647f38f69b8': 'romanian_deadlift',
  // Sumo Deadlift
  '04bb102a-5742-5677-b55f-3dc7c2691bef': 'sumo_deadlift',
  // Stiff-Legged Barbell Deadlift
  '040619a9-6f73-5619-8e0a-846397795460': 'stiff_leg_deadlift',
  // Good Morning
  'e925c1f1-3db4-56ce-b02f-bb1529568e76': 'good_morning',
  // Front Barbell Squat
  '72b7f40f-ee9c-5e50-846d-03349b4d9c1b': 'front_squat',
  // Barbell Hip Thrust
  '0bacabe6-e88d-5ea7-8c04-6a4233474558': 'hip_thrust',
  // Barbell Lunge
  '11ee7b75-f959-5b9e-9324-049e902789fb': 'barbell_lunge',
  // Bent Over Barbell Row
  '4a8255e5-4222-555e-8e08-05b66471775a': 'barbell_row',
  // Reverse Grip Bent-Over Rows
  '3787780c-1e2b-57c8-971e-1b9f3d0f58bc': 'reverse_row',
  // Barbell Shoulder Press
  '6d419826-ef11-593c-842b-63dd295eb07d': 'barbell_shoulder_press',
  // Standing Military Press
  '941f66cd-a658-55d3-9066-27636cb99123': 'military_press',
  // Push Press
  'a4228a5f-f262-5994-aec9-033ae433fc22': 'push_press',
  // Upright Barbell Row
  'b44e746d-9751-5b89-ba79-ecb7ff7a5aef': 'upright_row',
  // Barbell Shrug
  '629cd12c-90cc-556e-b532-a5566288c189': 'barbell_shrug',
  // Barbell Curl
  'b88defa1-e33d-5716-a3a4-2f71bea4c39f': 'barbell_curl',
  // Close-Grip Standing Barbell Curl
  'ec53a057-fc4f-514b-957a-1fed1d51908b': 'close_curl',
  // Preacher Curl
  '78af49f3-15b0-5e73-98c5-81dea7ec3e87': 'preacher_curl',
  // Close-Grip Barbell Bench Press
  '3493a527-dec3-5b11-bd64-5ea710c00946': 'close_bench',
  // Wide-Grip Barbell Bench Press
  '6e65423d-bc41-5d44-abc5-98453330c1e8': 'wide_bench',
  // Barbell Incline Bench Press - Medium Grip
  'b1202feb-f806-5db1-84a4-b457453e52c5': 'incline_bench',
  // Decline Barbell Bench Press
  '397253ad-d8cc-52ce-8b55-217b23d9b0c0': 'decline_bench',
  // Floor Press
  '56b3b2d4-7f8f-5b82-addb-c153bc449c69': 'floor_press',
  // EZ-Bar Skullcrusher
  'f554b262-df10-54f5-bfc2-439ea57f5dcf': 'skullcrusher',
  // EZ-Bar Curl
  'd9b69e83-459b-5dcb-a5cd-64fe17a991a9': 'ez_curl',
  // Standing Barbell Calf Raise
  '60ae75fc-bdfa-53f0-8917-d7aea5fe45de': 'barbell_calf_raise',
  // Dumbbell Bench Press
  'aae3bbae-2649-5c35-8892-dc4d6aea77e6': 'dumbbell_bench',
  // Incline Dumbbell Press
  '6152ce72-09ea-5c7d-923c-0513ded7991a': 'incline_dumbbell_press',
  // Dumbbell Flyes
  '620d235f-c519-5986-954b-a0e67ddec5e0': 'flyes',
  // Incline Dumbbell Flyes
  'e3022ece-1b54-53c5-88d8-be33dc23f7d5': 'incline_flyes',
  // Dumbbell Shoulder Press
  'f973f3f5-6650-54c3-a3d7-c025483a0aef': 'dumbbell_shoulder_press',
  // Standing Dumbbell Press
  '64d130cc-3b2f-598b-aa5f-e0a730102c94': 'standing_dumbbell_press',
  // Arnold Dumbbell Press
  'f572670f-2284-5682-b87d-2f88e43ed018': 'arnold_press',
  // Side Lateral Raise
  '6023f492-a0e8-5a26-be59-fa7a8d18998f': 'lateral_raise',
  // Front Two-Dumbbell Raise
  'da311b22-6b59-56d8-93b8-f8c458af1f77': 'front_raise',
  // Reverse Flyes
  'bf308967-f0f4-5734-9bb5-c0687e57e7eb': 'reverse_flyes',
  // Dumbbell Bicep Curl
  '8e3b6577-fa55-5d47-9835-de41931f0a46': 'dumbbell_curl',
  // Hammer Curls
  '5b80545f-fcc3-5465-bb5e-231dd7527826': 'hammer_curl',
  // Incline Dumbbell Curl
  'e3a91bee-44c2-5218-950b-aa79b9098b6d': 'incline_curl',
  // Concentration Curls
  '98102d00-0264-58ec-8fb5-9061ee777938': 'concentration_curl',
  // One-Arm Dumbbell Row
  '2abe787a-48d9-5eb2-a153-f369bbcd0d5b': 'one_arm_row',
  // Bent Over Two-Dumbbell Row
  'a698de36-d1ff-5d0a-89fd-16149cd564e3': 'dumbbell_row',
  // Dumbbell Shrug
  'ca8f5ea0-921c-50e0-94b8-ac841ac702f1': 'dumbbell_shrug',
  // Dumbbell Lunges
  '9ffa60f9-6106-5a48-aa66-1a32948e7137': 'dumbbell_lunge',
  // Dumbbell Rear Lunge
  'f6e20e63-39ab-532a-8ebe-7d4d4efa1fef': 'rear_lunge',
  // Split Squat with Dumbbells
  'c4ae33ce-0fc5-54b5-9147-91b6dfa1a3f6': 'split_squat',
  // Dumbbell Squat
  '9a01b9df-aa18-574e-9f0b-56b5de5eca77': 'dumbbell_squat',
  // Goblet Squat
  'c96b5338-90db-5226-8082-986fd010b339': 'goblet_squat',
  // Stiff-Legged Dumbbell Deadlift
  'c7a9451a-aa96-55c5-8462-6e6b359eebd3': 'dumbbell_deadlift',
  // Bent-Arm Dumbbell Pullover
  '5cefe541-8b8c-5812-a876-d72c69683eab': 'pullover',
  // Tricep Dumbbell Kickback
  'e165956b-b61e-53a3-83c0-7b900ab9db64': 'kickback',
  // Standing Dumbbell Triceps Extension
  '37b2e694-cd03-5af3-a476-bff3fd4d7767': 'dumbbell_extension',
  // Dumbbell Side Bend
  'fdd1a135-1537-5024-85e9-42424cecc253': 'side_bend',
  // Triceps Pushdown
  '8f2ab896-6912-590c-8a70-9baba05e59cf': 'pushdown',
  // Triceps Pushdown - Rope Attachment
  'bdc74984-86b0-57bf-9f55-22f8e32544af': 'rope_pushdown',
  // Triceps Overhead Extension with Rope
  'a23ded4c-9165-5fc0-8a67-182eef7399e0': 'rope_extension',
  // Cable Crossover
  '3e73cd35-5d4e-5bca-a0a9-bda4fe03c1cc': 'crossover',
  // Low Cable Crossover
  '0c966e1e-3176-570b-9095-a287f9010784': 'low_crossover',
  // Face Pull
  '4b693ef2-7805-5903-bf5a-6d2d29cdc15f': 'face_pull',
  // Seated Cable Rows
  '7a528b1b-c6c6-5855-adb3-94a993bffc87': 'cable_row',
  // Wide-Grip Lat Pulldown
  'cc65a996-46cc-53fa-9e18-17942879ee7f': 'wide_pulldown',
  // V-Bar Pulldown
  '495c4ada-b744-58ce-a8f1-58b017206ab5': 'v_pulldown',
  // Underhand Cable Pulldowns
  'f1bf1602-a7d4-5cca-86e9-40340b04eabe': 'underhand_pulldown',
  // Straight-Arm Pulldown
  'ea0d3673-6793-551a-9d64-9c378637911d': 'straight_pulldown',
  // Standing Biceps Cable Curl
  'd8224466-b046-5a09-a0a6-0894080916b1': 'cable_curl',
  // Cable Hammer Curls - Rope Attachment
  'e745f0ee-d19c-5be5-8a60-087b7bf22267': 'rope_curl',
  // Cable Crunch
  '2eeadb92-bcc7-5507-b210-e61f00a44c22': 'cable_crunch',
  // Leg Press
  '862ad7f5-2513-50c2-a73b-3d955286afc9': 'leg_press',
  // Leg Extensions
  'f6b3333f-eb4c-5365-a989-de10cf672c6f': 'leg_extension',
  // Lying Leg Curls
  '0b81de2b-6c75-5e9c-ba2b-3a63af8cb92e': 'lying_leg_curl',
  // Seated Leg Curl
  'f23a86d4-fe9d-5684-baca-3c5afa785ce5': 'seated_leg_curl',
  // Hack Squat
  'ca4f77d0-dfd0-5d6f-baed-13d908d4b8f0': 'hack_squat',
  // Standing Calf Raises
  '01068995-7eb6-5763-85cb-369d18f89b8a': 'standing_calf',
  // Seated Calf Raise
  '497ac91d-858e-562d-8c6c-077e9a14fcf6': 'seated_calf',
  // Butterfly
  'd7bc5252-d9f8-51fc-a22d-6252f54098cc': 'butterfly',
  // Thigh Abductor
  '044dba2f-5951-5527-a0ba-e5b410366a34': 'abductor',
  // Thigh Adductor
  'de3a33d9-bbf7-5d74-ae1d-4088dac00371': 'adductor',
  // Pushups
  '5d73c025-84d5-5989-b5fd-c795cfdf9d15': 'pushup',
  // Push-Ups - Close Triceps Position
  '3768458d-0b74-537d-8150-777006b84fdd': 'close_pushup',
  // Incline Push-Up
  'd6108289-b6af-5a10-88a7-58e92336ab45': 'incline_pushup',
  // Decline Push-Up
  'dae40673-5c28-5c6f-affd-b8e1fa19b185': 'decline_pushup',
  // Pullups
  'd1a72e38-0193-5820-a682-c8cb03ee4541': 'pullup',
  // Chin-Up
  '214050dc-558d-51ce-bf18-956a0e5c09f9': 'chinup',
  // Dips - Chest Version
  'ceb96bea-9a10-5656-b774-9d5872fe1129': 'chest_dip',
  // Dips - Triceps Version
  '5f4324f4-e537-5da6-993a-7401bda397b3': 'triceps_dip',
  // Bench Dips
  '7d92330a-f0d1-5a7c-89c9-80763a6b4fd8': 'bench_dip',
  // Bodyweight Squat
  '528c74fc-261c-57c8-996a-f3d58f4357fc': 'air_squat',
  // Plank
  '35839064-3522-5fc3-8b1f-09022f1dc301': 'plank',
  // Side Bridge
  'b05ec638-b198-573e-a997-a22769415009': 'side_bridge',
  // Crunches
  '7013f0e4-61c7-5dfe-8f4f-d3d879626df3': 'crunch',
  // Sit-Up
  '6e9ceff1-87bc-5274-8cb4-852d7754117a': 'situp',
  // Reverse Crunch
  'a3ed1e4a-f703-5b24-b336-13ef15ebc6d0': 'reverse_crunch',
  // Hanging Leg Raise
  '12636b9d-46b5-5131-83a2-97914d489867': 'hanging_leg_raise',
  // Russian Twist
  '0d4dc5ff-a1e8-5c29-b5d4-455cf5a59388': 'russian_twist',
  // Mountain Climbers
  '7e333071-557e-5403-aa9b-0be87b7450df': 'mountain_climber',
  // Butt Lift (Bridge)
  '40579270-5fd3-5d84-9b40-25cf39853de3': 'glute_bridge',
  // Hyperextensions (Back Extensions)
  'bc724077-691d-5330-8e70-8a52d7d0a34c': 'back_extension',
  // Air Bike
  'fe2bd77d-64b5-539b-ba8e-b5350eb9ac80': 'air_bike',
  // Barbell Full Squat
  'f7913e97-7a53-591f-bf22-5f864fe3b9e2': 'full_squat',
  // Reverse Barbell Curl
  '510d81fa-a337-5dcb-ac5e-dcbeba9dfe4a': 'reverse_curl',
  // Seated Dumbbell Curl
  '9b00239f-3ef6-593a-8093-4463161ccad7': 'seated_dumbbell_curl',
  // Alternate Hammer Curl
  '68d289a4-8cdc-5471-823b-c2ca9fd61424': 'alternate_hammer_curl',
  // One Arm Dumbbell Preacher Curl
  '9ac168d8-c118-5eaa-b32e-434477d4f34d': 'one_arm_preacher_curl',
  // Palms-Up Barbell Wrist Curl Over A Bench
  'a29cf1ce-f1d7-52cd-b7a4-048552144373': 'wrist_curl',
  // Weighted Pull Ups
  '87361933-9bf9-5511-9cfb-30f174c1c179': 'weighted_pullup',
  // Smith Machine Overhead Shoulder Press
  '75b030a2-16fd-5178-b1b7-7d4f23459453': 'smith_shoulder_press',
  // Smith Machine Close-Grip Bench Press
  '1fc303d1-23d8-5e7a-aaaf-5f94c4a190e7': 'smith_close_bench',
  // Full Range-Of-Motion Lat Pulldown
  'afb4979b-85a9-5ee9-b4c4-220f6c2c747f': 'full_pulldown',
  // Rope Straight-Arm Pulldown
  'f2b1d360-e5a1-55a5-acbd-8206c26291f0': 'rope_straight_pulldown',
  // Cable One Arm Tricep Extension
  '4c264e57-40a6-5bcb-b155-caafcba00220': 'one_arm_pushdown',
  // Standing One-Arm Cable Curl
  '94170f9a-e399-53be-98fc-d5967e901352': 'one_arm_cable_curl',
  // Cable Preacher Curl
  'c9294010-1432-5fa6-80e7-e82f2c40885f': 'cable_preacher_curl',
  // Cable Rope Overhead Triceps Extension
  'bc6eeace-e0b2-51f8-98ae-4003decab3de': 'rope_overhead',
  // Cable Rear Delt Fly
  'c34148e7-ef18-5917-98ce-ff1a7b009766': 'cable_rear_fly',
  // Incline Cable Flye
  'a5ef07ed-c382-50aa-9eb8-e35a3f6427da': 'incline_cable_fly',
  // Kneeling Single-Arm High Pulley Row
  '74edd340-7b5f-57c4-be4c-25bea0297891': 'kneeling_row',
  // Leverage Incline Chest Press
  'bb943bca-06c6-53b8-ac0f-4aa83b00058a': 'machine_incline_press',
  // Ab Crunch Machine
  '397448ec-a9fc-5372-93c2-07d27554d257': 'ab_machine',
  // Walking, Treadmill
  '3deee490-d3dd-530b-845b-3e75e447fadb': 'treadmill',
};

/// The movement of an exercise the app does not know, by the name people give
/// it when they add it themselves (DECISIONS 394). In small letters, without
/// what stands in brackets.
const Map<String, String> kFiguresByName = {
  'pec fly': 'butterfly',
  'high to low cable fly': 'crossover',
  'low to high cable fly': 'low_crossover',
  'cable chest fly': 'cable_chest_fly',
  'triceps pushdown': 'pushdown',
  'triceps pushdown single arm': 'one_arm_pushdown',
  'cable overhead triceps extension with v-bar': 'vbar_overhead',
  'cable lateral raise': 'cable_lateral_raise',
  'rear delt machine fly': 'rear_delt_machine',
  'seated cable face pull on floor': 'floor_face_pull',
  'diverging seated row': 'diverging_row',
  'plate loaded seated row': 'plate_row',
  'larsen press': 'larsen_press',
  'larsen bench press': 'larsen_press',
  'larson press': 'larsen_press',
  'larson bench press': 'larsen_press',
};
