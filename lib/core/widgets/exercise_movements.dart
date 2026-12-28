/// Which exercises move in 3D, and which movement they show (DECISIONS 393).
/// Every exercise of the app is here; the photos are for phones that cannot draw. The
/// same list, by name, is in `docs/ontwerp/ronde19/bron/oefeningen.json`.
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
  // Smith Machine Bench Press
  'a9c80301-8019-5403-830b-f6938ce89d99': 'smith_bench',
  // Smith Machine Incline Bench Press
  '4c33ae08-1ba4-516d-ab25-55f02025e569': 'smith_incline_bench',
  // Smith Machine Decline Press
  'd05ff065-0660-56c7-b1a9-2904fb4095b9': 'smith_decline_bench',
  // Decline Dumbbell Bench Press
  '06f61f2f-6611-5df7-a773-8e6505e6f013': 'decline_dumbbell_bench',
  // Decline Dumbbell Flyes
  'ccaee777-cf30-5522-969a-8fb4937a9520': 'decline_flyes',
  // Dumbbell Bench Press with Neutral Grip
  'c56058d3-c746-5487-a1b7-c0f520472e66': 'neutral_dumbbell_bench',
  // Hammer Grip Incline DB Bench Press
  'eb955f52-b9c4-5e2a-9aa9-aea77ff87390': 'hammer_incline_press',
  // Flat Bench Cable Flyes
  '72d333b2-a418-517f-989b-ac2684bb7bc4': 'flat_cable_fly',
  // Straight-Arm Dumbbell Pullover
  '96a1e125-662d-5d1a-8095-589fe6708f9f': 'straight_pullover',
  // Push-Up Wide
  '82c252b8-c6ba-51a7-ade3-f5c129cfce43': 'wide_pushup',
  // Machine Bench Press
  '44daf035-5b21-5dcd-952a-427fdf547d5a': 'machine_bench',
  // Leverage Chest Press
  '7d9c1a79-2d1a-5f01-a966-1143bb2acee2': 'machine_chest_press',
  // Machine Shoulder (Military) Press
  '10963814-fb3e-5050-8896-802963e59f76': 'machine_shoulder_press',
  // Leverage Shoulder Press
  '46312628-f7f7-5085-ba41-8486232d3c2b': 'plate_shoulder_press',
  // Dip Machine
  '81ab97e4-9b8e-599a-91b7-bb71ea2bc858': 'dip_machine',
  // Standing Cable Chest Press
  '7ec264c6-fea4-543d-965c-b205dbd6a501': 'cable_chest_press',
  // Single-Arm Cable Crossover
  'cce1dc68-156a-5fe8-8cc0-de347c5e1d24': 'one_arm_crossover',
  // T-Bar Row with Handle
  'ec3359e4-2107-56ea-b06e-44d0a6adc1b3': 't_bar_row',
  // Lying T-Bar Row
  '7e2ed30d-3cd8-571d-8d35-80da33bbc055': 'lying_t_bar_row',
  // Smith Machine Bent Over Row
  '779d8100-c36e-5373-a816-b153ee8be28b': 'smith_row',
  // Bent Over Two-Dumbbell Row With Palms In
  '73fe9ca5-eca4-57c5-906c-b29e5473f936': 'neutral_dumbbell_row',
  // Dumbbell Incline Row
  '71949ac7-4c5a-5eb0-8821-63861388dcd4': 'incline_dumbbell_row',
  // Inverted Row
  '612e2c21-179d-5d46-a234-91da2b1d2298': 'inverted_row',
  // Seated One-arm Cable Pulley Rows
  '1088c059-362a-51fc-b897-e932807b3012': 'one_arm_cable_row',
  // Leverage High Row
  'b502b431-2470-500a-8f53-a516554bb9c6': 'machine_high_row',
  // Leverage Iso Row
  '4f274755-4911-5618-a4f9-43682f35bf09': 'machine_iso_row',
  // Barbell Rear Delt Row
  '0e8f6467-759f-599b-8b3e-57666aca3dd1': 'rear_delt_row',
  // One Arm Lat Pulldown
  'eb2636e3-cfd8-5225-9b35-f9e3b0d1ad1c': 'one_arm_pulldown',
  // Close-Grip Front Lat Pulldown
  '39eeb68b-e938-547b-ae81-799676a2c920': 'close_pulldown',
  // Wide-Grip Pulldown Behind The Neck
  '56fcd9c9-9e33-5397-9cfe-115a13ee1603': 'behind_neck_pulldown',
  // Kneeling High Pulley Row
  '6f55f1c4-a563-5574-9e99-b38d28bbb3d4': 'kneeling_pulldown',
  // Rack Pulls
  '9e5501db-0b48-5ec9-bc37-218d73765831': 'rack_pull',
  // Deficit Deadlift
  '38cc86de-513d-5738-82c0-3f070a900686': 'deficit_deadlift',
  // Trap Bar Deadlift
  '57b1abb4-0beb-5b46-ab4c-9a2f461745b7': 'trap_bar_deadlift',
  // Pull Through
  'f1e1b09f-e94f-5c1b-8a9e-7a0348b1b998': 'cable_pull_through',
  // One-Arm Kettlebell Swings
  '252a4179-ad91-5b31-b101-a4e46a1d9637': 'kettlebell_swing',
  // Seated Side Lateral Raise
  'b23b60a3-cfb6-56ca-b40f-fc91ace4cfc2': 'seated_lateral_raise',
  // Seated Bent-Over Rear Delt Raise
  '4b6ee5b6-1fdf-53ce-a267-00288057aa12': 'seated_rear_raise',
  // Standing Barbell Press Behind Neck
  '2d641b11-de4c-5114-be40-073376624e2b': 'behind_neck_press',
  // Front Cable Raise
  '9ac50f48-c03c-5dde-897a-a345f7b92962': 'cable_front_raise',
  // Front Plate Raise
  'b6e5f0a6-44ef-5f9a-8966-98927f591c21': 'plate_front_raise',
  // Dumbbell One-Arm Shoulder Press
  '857c92e4-c520-54b7-9845-bb2f4fa42ce3': 'one_arm_dumbbell_press',
  // Standing Palms-In Dumbbell Press
  '38ac10ca-36de-5b74-9871-16b30bf4dfeb': 'neutral_shoulder_press',
  // Standing Alternating Dumbbell Press
  '46e9902c-02e8-5db7-80cb-cad4646f0882': 'alternate_dumbbell_press',
  // Cable Shoulder Press
  '1cf6c4c5-1cc1-5871-82e7-379573d4318c': 'cable_shoulder_press',
  // Band Pull Apart
  '9fc70c45-b0f2-5cd2-9a97-cd4f32178b91': 'band_pull_apart',
  // Handstand Push-Ups
  'dac6dda7-9741-56e8-b25e-e4a996b1ea48': 'handstand_pushup',
  // External Rotation with Cable
  'b67d268a-283c-5aec-b7fa-5124a3b9fcec': 'cable_external_rotation',
  // Kettlebell Thruster
  '0a3bb114-be80-5dd8-a8b6-54a66e2c6c96': 'kettlebell_thruster',
  // Cable Shrugs
  '8ecdd022-7582-5869-ae2a-ae459132b992': 'cable_shrug',
  // Barbell Shrug Behind The Back
  'f9381461-b249-52d4-b6d4-d8a74d1f2590': 'behind_back_shrug',
  // Upright Cable Row
  'bbc6d283-45ad-5f70-9780-5fdd28914261': 'cable_upright_row',
  // Standing Dumbbell Upright Row
  'd2d548c2-beac-526f-a36c-6dbc52c15662': 'dumbbell_upright_row',
  // Dumbbell Alternate Bicep Curl
  'efaccd06-4dfc-58a3-bef5-188b8d839ee7': 'alternate_curl',
  // Cross Body Hammer Curl
  '6ea98111-8192-531b-a80a-0793bab57d24': 'cross_body_curl',
  // Incline Hammer Curls
  '317e608b-01e2-5176-9e23-31e60e160de6': 'incline_hammer_curl',
  // Zottman Curl
  '63818d9b-2412-5091-a816-75137f081586': 'zottman_curl',
  // Spider Curl
  'fb50b6c7-5ca3-5f82-9e39-24206de50b5b': 'spider_curl',
  // Wide-Grip Standing Barbell Curl
  '4a23a55a-eb42-5144-85c0-8b4ea14ae893': 'wide_curl',
  // High Cable Curls
  '305a396a-55d4-551f-a71c-67adf65cd2c0': 'high_cable_curl',
  // Two-Arm Dumbbell Preacher Curl
  'ceba0e2c-42bd-5013-b3d7-47eac4401c58': 'dumbbell_preacher_curl',
  // Machine Preacher Curls
  'f1c2b68d-b215-5884-8ad7-a821fabc6d59': 'machine_preacher_curl',
  // Reverse Cable Curl
  '0d6031c7-47ce-5153-ac9b-65fdc46d6d53': 'reverse_cable_curl',
  // Seated Triceps Press
  '62f62813-a29e-5f14-93ea-668f836a665e': 'seated_triceps_press',
  // Dumbbell One-Arm Triceps Extension
  'e93a4954-c771-5cac-9234-c845e0d61684': 'one_arm_extension',
  // Lying Dumbbell Tricep Extension
  '84a894e4-9bbf-5f38-a458-e05fc5d6a27d': 'lying_dumbbell_extension',
  // Tate Press
  'a7942f58-7867-5b32-aa0b-83c90e2f05ca': 'tate_press',
  // Reverse Grip Triceps Pushdown
  '91be9f1e-f8b3-58fe-9ab5-881edffb768a': 'reverse_pushdown',
  // Triceps Pushdown - V-Bar Attachment
  '11b8bc4f-40db-5abc-91bf-bf0aa8250d86': 'vbar_pushdown',
  // Standing Overhead Barbell Triceps Extension
  '0cd537f2-32c7-5196-82c5-f8cf050a710d': 'barbell_overhead_extension',
  // Palms-Down Wrist Curl Over A Bench
  'ff63f802-e7e6-50c5-8165-caa49b636fca': 'reverse_wrist_curl',
  // Smith Machine Squat
  '7a6d139e-401a-5ba9-a487-c5ed555de1fe': 'smith_squat',
  // Overhead Squat
  'ad21b570-10aa-550c-8912-207bd9985f5d': 'overhead_squat',
  // Box Squat
  '474ae0f9-e0cc-5df8-b20d-11e56cec03be': 'box_squat',
  // Barbell Step Ups
  '7695c2b4-2833-519d-b897-e2dc2a027a4f': 'barbell_step_up',
  // Dumbbell Step Ups
  'e494b590-fa42-5ea1-8f41-924617d76a1e': 'dumbbell_step_up',
  // Plie Dumbbell Squat
  'c98f6317-ea5c-5c49-9da0-929eb505f745': 'plie_squat',
  // Barbell Glute Bridge
  '81af608b-4c51-5b9b-9c15-a68adcbd1440': 'barbell_glute_bridge',
  // Single Leg Glute Bridge
  '3672fbe2-541a-5189-a9de-f114efc2308d': 'single_leg_bridge',
  // Glute Kickback
  'f7684500-5da4-5cb3-9ea6-c44a1b962219': 'glute_kickback',
  // One-Legged Cable Kickback
  '30884f9d-6b81-5826-8534-6b6c21f6a66c': 'cable_kickback',
  // Single-Leg Leg Extension
  '567e92d3-e26d-5d31-839a-c4fd218f36a6': 'single_leg_extension',
  // Freehand Jump Squat
  'f562e06f-cf3e-5904-b1ea-44238a3a5410': 'jump_squat',
  // Smith Machine Calf Raise
  '016e8c26-da79-5d77-9686-00ab67791184': 'smith_calf_raise',
  // Standing Dumbbell Calf Raise
  '120cbb69-916c-52bb-b1af-e1b7164f5bf8': 'dumbbell_calf_raise',
  // Calf Press On The Leg Press Machine
  '04fca0e0-97aa-55a3-99a6-328d4049939f': 'leg_press_calf',
  // Superman
  '8ebd1107-763d-50cc-a5b3-ccd6f164fb29': 'superman',
  // Ab Roller
  'fce70ab6-1d83-564e-a766-366efe547483': 'ab_wheel',
  // Decline Crunch
  '05a66969-e475-52e0-852b-3c8f719eeeee': 'decline_crunch',
  // Dead Bug
  'b9e80102-6ab4-5695-b650-364a950a556f': 'dead_bug',
  // Flat Bench Lying Leg Raise
  '5e40db7a-07f1-5c1e-9a6e-d96341afefef': 'lying_leg_raise',
  // Knee/Hip Raise On Parallel Bars
  'e4b0a4a3-8536-516c-829a-8a0b1f21defd': 'parallel_knee_raise',
  // Pallof Press
  '4732f437-5c44-5c4c-8f8e-103dfd6e65d1': 'pallof_press',
  // Standing Cable Wood Chop
  '8f1a1571-e491-5dbc-aab2-b0e1ff121b77': 'wood_chop',
  // Running, Treadmill
  'd7f0264a-07eb-5d9c-9b0d-1a9c5a191d14': 'running',
  // Farmer's Walk
  '5a46000c-50e6-5dd6-85de-1467800d9ee2': 'farmers_walk',
  // Bicycling, Stationary
  '41d2f4ba-ee14-55f1-982a-db167e81a3f7': 'stationary_bike',
  // Rowing, Stationary
  '6fb5b765-46dd-5ea7-b0d5-a04bbbbb43ba': 'rowing_machine',
  // Seated Dumbbell Press
  '80da8abf-4c16-5340-9e40-5f9867716246': 'dumbbell_shoulder_press',
  // Seated Barbell Military Press
  '4b64b4dd-f5c7-5908-a582-73e274e9dd5e': 'barbell_shoulder_press',
  // Cross-Body Crunch
  '445c8b2a-6dbf-5330-8107-e39c47dffd21': 'cross_body_crunch',
  // 3/4 Sit-Up
  '5f0611d0-5763-5e54-b2a9-518ab5f619a3': 'three_quarter_situp',
  // Crunch - Hands Overhead
  '3b346b09-b2e1-5d9f-b17a-f6a4973067ab': 'overhead_crunch',
  // Alternate Heel Touchers
  '0a79eb86-34a3-5a37-a7f5-8a4f422d8014': 'heel_touchers',
  // Decline Oblique Crunch
  '96380f4f-b656-5c9d-bc0d-df00afe4e784': 'decline_oblique_crunch',
  // Flat Bench Leg Pull-In
  'd94f99bb-7bea-52ed-b748-4a553a78e6c4': 'bench_leg_pull_in',
  // Seated Leg Tucks
  '61a77667-46fd-516b-85cd-76e987287e0b': 'seated_leg_tuck',
  // Jackknife Sit-Up
  'bcc11c16-a552-540b-96d0-8c20400843e5': 'jackknife',
  // Flutter Kicks
  '82ca90fa-2552-58ca-a04d-362339ac1061': 'flutter_kicks',
  // Scissor Kick
  '0e100eba-d278-58cc-aff1-0073a1945119': 'scissor_kick',
  // Toe Touchers
  '947f4fa4-a812-57d2-9607-85ec9fd75bd3': 'toe_touchers',
  // Exercise Ball Crunch
  '350e498f-73fe-562c-9b2f-f85df96e0bb2': 'ball_crunch',
  // Exercise Ball Pull-In
  '8208ac8d-3595-5795-8438-414c43bf919a': 'ball_pull_in',
  // Push-Ups With Feet On An Exercise Ball
  '06464bf8-0ebf-5171-9b22-a6466102db95': 'ball_pushup',
  // Hanging Pike
  '5084b910-a6db-517b-a608-91728c1633c6': 'hanging_pike',
  // Barbell Ab Rollout - On Knees
  '82cd5be6-3cc4-5af6-be82-821ac5dcdd03': 'barbell_rollout',
  // Barbell Side Bend
  '0e61cd2b-0372-5e92-855c-57fb41c18894': 'barbell_side_bend',
  // Seated Barbell Twist
  '7b57b817-d1a4-5883-8830-31e66a11f58f': 'seated_barbell_twist',
  // Cable Seated Crunch
  '0ce69054-14ca-5f5f-b8c1-b3a298962cfa': 'cable_seated_crunch',
  // Standing Rope Crunch
  '7516edd2-f216-53ca-815e-c015d406f5cf': 'standing_rope_crunch',
  // Alternate Incline Dumbbell Curl
  '768d7018-6efd-57d8-83ac-ba33ec827f39': 'alternate_incline_curl',
  // Preacher Hammer Dumbbell Curl
  '7f4c072e-1ec4-5b80-b165-1989d1cca51b': 'preacher_hammer_curl',
  // Seated Dumbbell Inner Biceps Curl
  '4d495acb-570c-5069-8a51-94fab018e7cc': 'inner_biceps_curl',
  // Standing Dumbbell Reverse Curl
  'f59643fd-e884-511b-a602-d62c6a07d8f7': 'reverse_dumbbell_curl',
  // Lying Cable Curl
  '9d0d793a-4c99-5bf4-8a4d-131b92df4a05': 'lying_cable_curl',
  // Reverse Barbell Preacher Curls
  'd4dd69a7-188c-5c96-a912-160edb261209': 'reverse_preacher_curl',
  // Close-Grip EZ Bar Curl
  'bf8b50bd-e88f-5b20-8aa4-0aeb41f81c5d': 'close_ez_curl',
  // Standing Concentration Curl
  '424fc2d8-1ac6-5fc6-b5dc-3e6fb47fb826': 'standing_concentration_curl',
  // Alternating Cable Shoulder Press
  '3827e8d1-214c-5aa5-8e02-2ee5b6590d22': 'cable_alternate_press',
  // Seated Cable Shoulder Press
  'e5434e88-9cce-5c53-98b4-67bdb1cdc3dd': 'cable_seated_press',
  // Cable Seated Lateral Raise
  '317dc703-5d4b-5dd5-a90a-10461d0c440e': 'cable_seated_lateral',
  // Cable Internal Rotation
  '5f5ca3fd-d260-5820-996c-9006727f4d6d': 'cable_internal_rotation',
  // Cable Rope Rear-Delt Rows
  '967107e1-763b-566e-a833-29813a709894': 'cable_rear_delt_row',
  // Alternating Deltoid Raise
  '0c23101e-c100-5e3d-a9bf-930bd335aa8b': 'alternating_deltoid_raise',
  // Side Laterals to Front Raise
  '084ad75d-34b4-52e4-a3a8-ef0e389155aa': 'laterals_to_front',
  // Cuban Press
  '84de4c51-1531-5813-9d8f-42ef739a9ddd': 'cuban_press',
  // Dumbbell Scaption
  '673c9cbb-4044-52fc-8b42-4169bc6c8fb3': 'scaption',
  // Front Incline Dumbbell Raise
  '9fabd204-66ea-5acc-a142-3b0788e6c3af': 'front_incline_raise',
  // One-Arm Side Laterals
  'b6f647f2-d74b-573b-9eef-c3430d5c0eb9': 'one_arm_lateral',
  // Push Press - Behind the Neck
  'a9a4a7ec-c265-5460-83e7-75f36575cb01': 'push_press_behind_neck',
  // Two-Arm Kettlebell Military Press
  'd90031c3-31ec-5451-83a8-941795348199': 'kettlebell_press',
  // Power Clean
  '77f35fa7-c53a-5780-bf5a-23651975e76a': 'power_clean',
  // Hang Clean
  '005082bb-bdde-55af-89cd-6665a37cf1c2': 'hang_clean',
  // Smith Machine Upright Row
  '0b75bf8c-9ed5-5093-8ccb-71a36e11215d': 'smith_upright_row',
  // Smith Machine Behind the Back Shrug
  '14d2969d-b3fc-58d5-8bf2-f9def8f28398': 'smith_behind_shrug',
  // Calf-Machine Shoulder Shrug
  '0d384e0c-0b41-5167-ad8f-cfbc3863859e': 'calf_machine_shrug',
  // One Arm Dumbbell Bench Press
  '80de1f09-5866-5067-bd51-cbd3d861bbe2': 'one_arm_dumbbell_bench',
  // Cable Chest Press
  '6bf8ad02-7da7-5097-8a44-d05c05bd4afe': 'seated_cable_press',
  // Incline Cable Chest Press
  '15bf075c-ad76-5f7e-b3d1-88a1da2631c6': 'incline_cable_press',
  // Incline Push-Up Wide
  '7b6ede8e-74e9-5641-9c74-5105d368c671': 'wide_incline_pushup',
  // Incline Push-Up Close-Grip
  '5c208c46-0597-58ec-b0ec-d539bfcda303': 'close_incline_pushup',
  // Single-Arm Push-Up
  '24a37862-212f-55c0-89ca-65e95c26fa2a': 'one_arm_pushup',
  // Plyo Push-up
  'b629e163-5c63-5cbc-a4f4-ad846b7a9f21': 'plyo_pushup',
  // Leverage Decline Chest Press
  '9497155a-acaf-5960-be1f-6dba7e9c1f0b': 'machine_decline_press',
  // Barbell Guillotine Bench Press
  '6aa4010b-797d-5e39-a974-9b6f1732f36a': 'guillotine_press',
  // JM Press
  '8d2f3e8f-99c3-58bc-a776-4bbddcf00eb5': 'jm_press',
  // Close-Grip Dumbbell Press
  '76e56147-0dea-5668-a9ad-2603ee687037': 'close_dumbbell_press',
  // Dumbbell Floor Press
  'ddd3f2b6-6ad0-574f-b807-c83b3f8ed992': 'dumbbell_floor_press',
  // Decline EZ Bar Triceps Extension
  '937ae105-c3d6-54aa-ab20-5e345867c69c': 'decline_ez_extension',
  // Incline Barbell Triceps Extension
  'e8792618-eefb-5728-b96e-16d90f3a4579': 'incline_barbell_extension',
  // Cable Incline Triceps Extension
  'cdf62be9-9c26-5701-b6f4-4e5646c2beeb': 'cable_incline_extension',
  // Cable Lying Triceps Extension
  '6794d5bd-de13-59a7-89d3-3f12246c219c': 'cable_lying_extension',
  // Machine Triceps Extension
  'c9716d1e-da5e-5694-b772-e8ca063881e9': 'machine_triceps_extension',
  // Standing Bent-Over Two-Arm Dumbbell Triceps Extension
  '1b2ff20c-ad8b-59e6-ac7f-d1c9f5d68598': 'bent_over_extension',
  // Weighted Bench Dip
  '40467706-3a06-50bc-b46e-97e978feb6b0': 'weighted_bench_dip',
  // Reverse Triceps Bench Press
  '698d0ccc-2626-5f85-9005-7ef39862b9cf': 'reverse_triceps_bench',
  // Inverted Row with Straps
  '252e4312-cb68-554f-84c9-63eaad3b81c7': 'strap_row',
  // V-Bar Pullup
  'c7638f28-b279-52a3-b27d-f5a8074a5cad': 'vbar_pullup',
  // Scapular Pull-Up
  '052a7994-8cff-5e9a-a4a3-a27e61794a94': 'scapular_pullup',
  // Mixed Grip Chin
  '709413fa-08ac-534b-934e-7ccdb8c49d2a': 'mixed_chin',
  // Wide-Grip Rear Pull-Up
  'b334cdaa-118c-584a-a9a5-8c47180c1198': 'behind_neck_pullup',
  // Alternating Renegade Row
  '0df2e261-d270-5a3c-85d1-5b1258aeba94': 'renegade_row',
  // Bent-Arm Barbell Pullover
  '14e6e2b6-6f8d-51b7-a551-1eb90093a2c5': 'barbell_pullover',
  // Two-Arm Kettlebell Row
  'e67cd3a0-3c7d-54d9-9598-0774b5743d3d': 'kettlebell_row',
  // Barbell Hack Squat
  '3ec2b511-3525-5a34-a1cc-6dce90582941': 'barbell_hack_squat',
  // Zercher Squats
  'a3203dd4-6575-5823-9db7-3496ebc00e85': 'zercher_squat',
  // Wide Stance Barbell Squat
  '1901bbf7-df46-5175-93d9-3f77348054b8': 'wide_squat',
  // Narrow Stance Squats
  'd0eaabd2-ceb6-5062-ad9b-dae410166268': 'narrow_squat',
  // Narrow Stance Leg Press
  '54d62526-9f7d-5193-a1e4-25a7292f4998': 'narrow_leg_press',
  // Dumbbell Squat To A Bench
  '129a691e-3702-559b-a572-da058fdaab4d': 'dumbbell_bench_squat',
  // Front Squats With Two Kettlebells
  'ab5d45af-f50a-5170-ad51-7cf8610ae767': 'kettlebell_front_squat',
  // Kettlebell One-Legged Deadlift
  'dc12050f-d74d-5173-b10e-9933a2b23db1': 'single_leg_deadlift',
  // Seated Good Mornings
  'f624731c-d3f5-5cd5-8100-52ed17fa489d': 'seated_good_morning',
  // Smith Machine Stiff-Legged Deadlift
  'c44e1ce0-7504-59d3-9fb3-eff63a1fe072': 'smith_deadlift',
  // Smith Single-Leg Split Squat
  '4133c3d1-d667-5db7-85da-04cb63dd0a2a': 'smith_split_squat',
  // Ball Leg Curl
  '1a81e5c0-bfc9-59fb-b6c0-3de28c3f6b5d': 'ball_leg_curl',
  // Physioball Hip Bridge
  '5764c646-0c4c-511e-b7ef-e24bec86f4fa': 'ball_bridge',
  // Barbell Seated Calf Raise
  '0e92e052-ea50-5317-b301-4b7e5e23cf52': 'seated_barbell_calf',
  // Weighted Jump Squat
  '2ef405f4-2c56-56f3-a11f-5f803e745aba': 'weighted_jump_squat',
  // Overhead Cable Curl
  '7f1597b4-e846-5e87-8da0-a7227af8cc1f': 'high_cable_curl',
  // Machine Bicep Curl
  'd590ae13-e173-5aac-b0f6-e9ce1896692d': 'machine_preacher_curl',
  // Standing Low-Pulley Deltoid Raise
  '1543e233-d56a-533c-8680-a0d1a9865ab8': 'cable_lateral_raise',
  // Reverse Machine Flyes
  '631cdb4d-4f9e-5e71-a5b2-19745494e77d': 'rear_delt_machine',
  // Push-Ups With Feet Elevated
  'e1aba3bb-b5b1-55d4-8cd4-1eb91a2541b6': 'decline_pushup',
  // Incline Dumbbell Bench With Palms Facing In
  '894c23a9-9ca5-5ae5-a5cd-1c19a213f0bc': 'hammer_incline_press',
  // Decline Smith Press
  '5217dfcd-46c7-52a0-8844-1d812436f02e': 'smith_decline_bench',
  // Incline Push-Up Medium
  'eef4a2bb-5969-5ef5-aa76-d2bb697fd5c5': 'incline_pushup',
  // Neck Press
  '2c2c6f77-e8a6-547c-9749-ac899279ab88': 'guillotine_press',
  // Bent Over Two-Arm Long Bar Row
  '03d66fc2-7e26-5a3f-be38-4daa88eb8b3f': 't_bar_row',
  // Jogging, Treadmill
  '35154fd0-8235-56e0-813c-82b86665d5db': 'running',
  // Clean
  '6ae2a209-50fc-58bf-99f9-462956b5ede9': 'clean',
  // Power Jerk
  '64ad9295-e615-5a94-81f9-91af9bb76dce': 'power_jerk',
  // Clean and Press
  '3683c222-1cc2-54aa-9436-87ed25fa7a88': 'clean_and_press',
  // Clean and Jerk
  'b09cd694-13c2-57f7-9c18-d1b48afe452d': 'clean_and_jerk',
  // Split Jerk
  '71762ed2-1898-5734-9ddf-9a426806deab': 'split_jerk',
  // Snatch
  'b18578db-f8c6-58aa-9c43-dee07ce70d15': 'snatch',
  // Power Snatch
  '10f35dd7-b8ab-551f-8f81-3880b1de18e6': 'power_snatch',
  // Hang Snatch
  '0bd8a457-4ee8-5fc5-8318-988b1bc7f897': 'hang_snatch',
  // Clean Pull
  '63aeffc8-081e-5e21-bd6f-68032c343310': 'clean_pull',
  // Snatch Pull
  '30097190-5479-5067-a9f1-24e8982f019d': 'snatch_pull',
  // Snatch Deadlift
  'e9ecc4d4-7492-5f2c-ac79-984a69334cf5': 'snatch_deadlift',
  // Snatch Shrug
  'f745da50-5c34-5100-8e80-255b534c88da': 'snatch_shrug',
  // Romanian Deadlift from Deficit
  '3fb99651-e200-5b0d-b27e-ca29ce8029f5': 'deficit_romanian',
  // Wide Stance Stiff Legs
  '4303e09a-56e9-54ff-8d2b-5b66e966a598': 'wide_stiff_deadlift',
  // Stiff Leg Barbell Good Morning
  'bd473f0e-2b78-5ed3-a541-fa5beddf9ef7': 'stiff_good_morning',
  // Barbell Walking Lunge
  'e2700aa8-a155-59e0-97f4-b72dcbd8c72b': 'walking_lunge',
  // Bodyweight Walking Lunge
  '7b663a9d-804f-51a4-855c-0d6fc761c976': 'bodyweight_lunge',
  // Barbell Squat To A Bench
  '6a7f634a-fed2-59ef-938e-1fa20ea73b45': 'barbell_bench_squat',
  // Front Barbell Squat To A Bench
  '27616d6b-c732-5d7c-88df-a35ea4736031': 'front_bench_squat',
  // Front Squat (Clean Grip)
  'b4c8caff-9029-5812-bae8-7a5f0dd737a2': 'clean_front_squat',
  // Barbell Side Split Squat
  'cdc5571e-e21e-5879-8548-364c3c7ea519': 'side_split_squat',
  // One Leg Barbell Squat
  '149b4c04-493c-5596-9699-7658746f3f79': 'one_leg_squat',
  // Drag Curl
  '511723fb-0b45-5b7f-bc40-cb1896444b99': 'drag_curl',
  // Landmine 180's
  '22e3ac01-ae6c-5c75-bf5a-e4b0abd41eb6': 'landmine_twist',
  // Single-Arm Linear Jammer
  'd05baf06-4d89-5029-945b-86cd66249b4f': 'one_arm_landmine_press',
  // One-Arm Long Bar Row
  '1934de51-774d-51e9-9985-2fcee6102b47': 'one_arm_bar_row',
  // Incline Bench Pull
  '547332b2-1e95-58dc-b50b-bfad61cb1a62': 'incline_bench_pull',
  // Seated Palm-Up Barbell Wrist Curl
  'a03c92a8-30b1-5aa6-8712-c39b26593d65': 'seated_wrist_curl',
  // Seated Palms-Down Barbell Wrist Curl
  '64d36dbb-074a-52f2-9428-d1fae0f3e62e': 'seated_reverse_wrist',
  // Seated Dumbbell Palms-Up Wrist Curl
  '4302c2ac-53b1-5cc9-af57-364d03a8a338': 'seated_db_wrist',
  // Seated Dumbbell Palms-Down Wrist Curl
  '545ca81d-2682-568a-bc32-66c145ebcb45': 'seated_db_reverse_wrist',
  // Cable Wrist Curl
  'e5dedb99-c615-5e32-b94e-bf7c3957d4e1': 'cable_wrist_curl',
  // Palms-Up Dumbbell Wrist Curl Over A Bench
  'b01e4d25-6b1c-5952-a38b-0c6e1ed811f8': 'dumbbell_wrist_curl',
  // Palms-Down Dumbbell Wrist Curl Over A Bench
  '403b1e8e-c004-5b26-a9a2-d413129dd841': 'dumbbell_reverse_wrist',
  // Standing Palms-Up Barbell Behind The Back Wrist Curl
  'f4a23aab-cda0-546d-898f-6d7869a9d695': 'behind_wrist_curl',
  // Close-Grip EZ-Bar Press
  '2c626917-c9a4-5b67-9914-4c5c5cffdef0': 'close_ez_press',
  // Wide-Grip Decline Barbell Bench Press
  '53b3d091-a8b7-5ff2-abc6-2345e0cb801c': 'wide_decline_bench',
  // Standing Front Barbell Raise Over Head
  'e181b6f0-f3c1-5264-9c34-72837268d8bf': 'barbell_overhead_raise',
  // Standing Bradford Press
  '6779d9c8-1b20-57a4-b632-a40840386d21': 'bradford_press',
  // Around The Worlds
  '4ce02dec-3ec9-510b-ba36-895cd17391e8': 'around_the_worlds',
  // Incline Dumbbell Flyes - With A Twist
  'b42a6e77-600b-5452-967a-707333667c98': 'twist_flyes',
  // One-Arm Flat Bench Dumbbell Flye
  'f1a99523-44ff-529a-ae67-7b03419e88c1': 'one_arm_flye',
  // Alternating Floor Press
  '9e9c2f7e-d15d-590e-9098-231c9937c4c3': 'alternating_floor_press',
  // One-Arm Kettlebell Floor Press
  '43f6d78c-46f2-5bb7-b45c-671e8a3955d0': 'one_arm_floor_press',
  // Dumbbell Raise
  '5906287a-ac72-543a-a4c0-30eabd1ea23c': 'dumbbell_raise',
  // Dumbbell One-Arm Upright Row
  '089d7491-aa32-5d15-a0ad-238506e5a7f1': 'one_arm_upright_row',
  // Front Dumbbell Raise
  '5fb5ef52-6ddb-555b-8a9f-8440f93000e9': 'alternate_front_raise',
  // Standing Palm-In One-Arm Dumbbell Press
  'f72ee0be-8380-5250-84f1-018064a8d36f': 'palm_in_one_arm_press',
  // Single Dumbbell Raise
  'e99b0137-83fd-52c4-85f9-7875cfa98ec0': 'single_dumbbell_raise',
  // Kettlebell Arnold Press
  '4570f40b-f038-5b66-a03d-d7bad0a30e65': 'kettlebell_arnold',
  // Kettlebell Seated Press
  'ccc379a6-2598-5fdc-9d49-cb504f94a0c0': 'kettlebell_seated_press',
  // Kettlebell Seesaw Press
  '9ec54670-915e-5a78-aeb6-497c930ffbec': 'kettlebell_seesaw',
  // One-Arm Kettlebell Clean
  'f8422d6f-3dd4-5b26-9adc-7c8f6e6e237b': 'one_arm_kb_clean',
  // One-Arm Kettlebell Snatch
  'ec5a1776-863b-58dd-b36a-7036c4843870': 'one_arm_kb_snatch',
  // One-Arm Kettlebell Push Press
  '3e2591bf-26f0-59c6-bd3c-c9321bd82353': 'one_arm_kb_push_press',
  // One-Arm Kettlebell Row
  'cedf38a3-7ab4-54c5-a589-b544d303a770': 'one_arm_kb_row',
  // Alternating Kettlebell Row
  '5678659a-748f-53f9-bbf4-f60a6af43119': 'alternating_kb_row',
  // Kettlebell Sumo High Pull
  '0b699760-5901-5675-ab89-7f48a27e8d58': 'sumo_high_pull',
  // Kettlebell Pistol Squat
  'fc285c7b-9b33-557e-8432-bb4b5df3574f': 'pistol_squat',
  // Decline Dumbbell Triceps Extension
  'd0e3f190-d31e-5a0c-adab-ef732b26b7cf': 'decline_dumbbell_extension',
  // Seated Bent-Over Two-Arm Dumbbell Triceps Extension
  '8a687b95-4027-5515-98fa-0701f5fce3d6': 'seated_kickback',
  // Standing Bent-Over One-Arm Dumbbell Triceps Extension
  'be445dc9-7b96-5c06-991a-6c5bfa7e4967': 'standing_kickback',
  // Dumbbell Prone Incline Curl
  '6894a4df-aa08-58e7-8f66-a902fec5cc9b': 'prone_incline_curl',
  // Incline Inner Biceps Curl
  '09e473a1-76ee-5696-baf9-d973764906c2': 'incline_inner_curl',
  // Standing Inner-Biceps Curl
  'eeb2467d-2162-5a88-b807-bd2f78787913': 'standing_inner_curl',
  // Zottman Preacher Curl
  '440cd4e1-1d59-5ad5-8b7c-0e58a5afa05d': 'zottman_preacher',
  // Lying Supine Dumbbell Curl
  'e5424f58-e94c-5010-955e-d5a706dba004': 'lying_supine_curl',
  // Dumbbell Clean
  'c88a54e7-c2be-5346-b0b8-34ee8f6e4895': 'dumbbell_clean',
  // Weighted Crunches
  '3e5687b2-1232-53cb-98ff-16f8c2c3e2e1': 'weighted_crunch',
  // Oblique Crunches
  '5baafb9e-562f-5cd7-a78e-9705142c94ca': 'oblique_crunch',
  // Leg Pull-In
  '410a6ac0-82de-5f14-bccf-8ed9b0f6b055': 'leg_pull_in',
  // Tuck Crunch
  '38d6923c-46b0-5b55-9234-6b0c289d6f19': 'tuck_crunch',
  // Elbow to Knee
  '37c3545c-17e7-58b3-b0bf-82154c66ad1c': 'elbow_to_knee',
  // Bent-Knee Hip Raise
  'cbf708d8-2cb9-5faa-ae7c-faa6d77e89be': 'bent_knee_hip_raise',
  // Crunch - Legs On Exercise Ball
  '0efa973c-e91c-5486-aa09-16e1478a2492': 'ball_leg_crunch',
  // Plate Twist
  'd6859e66-8290-5eca-9f17-7ebab8de9d5f': 'plate_twist',
  // Cable Reverse Crunch
  '561bddcc-ea48-5fcc-a151-e342f71a8231': 'cable_reverse_crunch',
  // Kneeling Cable Crunch With Alternating Oblique Twists
  '32371fc2-8314-5d7d-a1a9-3bf564b64e03': 'kneeling_twist_crunch',
  // Standing Cable Lift
  'eaae399e-5f00-50cd-97ac-5c925b18561a': 'cable_lift',
  // Bent Over Low-Pulley Side Lateral
  'c9da1d60-1865-5839-b26d-4e74954e4ff7': 'bent_cable_lateral',
  // Cable Iron Cross
  'c87c4807-c635-5ca2-83c9-ca7e843756f3': 'cable_iron_cross',
  // Cable Hip Adduction
  '9e7744ca-c6c5-52a3-856f-fecc4b5d6dc8': 'cable_hip_adduction',
  // Standing Low-Pulley One-Arm Triceps Extension
  'c73d4678-279d-50f1-aa7a-1225d87c97a7': 'one_arm_low_extension',
  // Shotgun Row
  '465eeacc-9248-53d1-887b-bfc320b3c939': 'shotgun_row',
  // Lateral Raise - With Bands
  'a828fd4e-cb81-517c-a8f2-4c5e6b728442': 'band_lateral_raise',
  // Upright Row - With Bands
  '92b34a36-7a4a-5364-9edb-199a579a95a1': 'band_upright_row',
  // Shoulder Press - With Bands
  'cc444bac-5f49-5b27-910e-be6230a2afd1': 'band_shoulder_press',
  // Squats - With Bands
  'b3abb74a-aca5-5a99-8ca4-6552ba5bfc90': 'band_squat',
  // Band Good Morning
  'f1112624-1b07-5735-9e6e-58e5e4b4c2fa': 'band_good_morning',
  // External Rotation with Band
  'f3121813-80b8-5350-9a1d-884187fb4b6c': 'band_external_rotation',
  // Cross Over - With Bands
  '1b03df21-0986-57d3-b1c4-d5152e9e0015': 'band_crossover',
  // Band Skull Crusher
  'a4b1ebb1-adff-535b-982e-77469de5fd76': 'band_skull_crusher',
  // Band Assisted Pull-Up
  '17b01398-f0af-5c4c-9c08-bfd1c0320428': 'band_pullup',
  // Star Jump
  '6bd0ea0e-4d32-574c-b5d3-8cd847bdf6a0': 'star_jump',
  // Rope Jumping
  '924e1162-a5ca-5828-b25a-671e2806a736': 'rope_jumping',
  // Natural Glute Ham Raise
  '5a653150-069e-5a40-aecc-d9f61b2a58f5': 'nordic_curl',
  // Rope Crunch
  '804718a1-da62-5abb-98bf-563b0537d29e': 'cable_crunch',
  // Parallel Bar Dip
  '37b11c2f-73a6-50bc-85a4-b0f66281a886': 'triceps_dip',
  // Suspended Row
  '2295fd31-45c7-5bc7-b4d8-e3998fdc50e6': 'strap_row',
  // Seated Flat Bench Leg Pull-In
  'a35550b3-ac14-57b6-a818-400496e82e2a': 'seated_leg_tuck',
  // Bench Press - With Bands
  'f30b0685-425b-54db-901e-e02a4c5e907b': 'band_bench',
  // Bench Press with Chains
  'ec12ee68-2521-5f3a-8b75-5d18585b6451': 'chain_bench',
  // Box Squat with Bands
  'da52838a-6924-52c9-94fb-b0252ade8dc8': 'band_box_squat',
  // Box Squat with Chains
  'ff0c2a8c-b09a-599f-857b-b3e5770239a3': 'chain_box_squat',
  // Deadlift with Bands
  'fc6ddd02-5ba4-5300-8e60-7fece00f181b': 'band_deadlift',
  // Deadlift with Chains
  '178624b5-aeca-5fbe-83b5-cdcf81f46de9': 'chain_deadlift',
  // Floor Press with Chains
  '5ac18eb1-4c1b-501b-bc74-aa4f0e9bd4d9': 'chain_floor_press',
  // Rack Pull with Bands
  'c3414387-ea5e-529d-96b5-6cee750d0d03': 'band_rack_pull',
  // Reverse Band Bench Press
  '24e0f4b2-87f5-5f79-a00d-c26bb48e83f8': 'reverse_band_bench',
  // Reverse Band Box Squat
  '3a88bb2e-49a4-5075-9abb-e56e84c02355': 'reverse_band_box_squat',
  // Reverse Band Deadlift
  '73809c95-ceef-5df0-a8f1-9852a0030dcd': 'reverse_band_deadlift',
  // Reverse Band Power Squat
  '1db2b956-84af-5d78-a07b-d0ae6012be3f': 'reverse_band_squat',
  // Reverse Band Sumo Deadlift
  '7285ce97-4f98-526b-a2b9-4ce6a339e02a': 'reverse_band_sumo',
  // Squat with Bands
  'ed33af1e-94fe-5b9e-9bd9-f2183167faf4': 'band_barbell_squat',
  // Squat with Chains
  'b0ac90c7-1a4b-59a8-ac01-5c68f7bf973c': 'chain_squat',
  // Sumo Deadlift with Bands
  'c66eb674-7651-5b32-95d3-dcfe2c21e47b': 'band_sumo',
  // Sumo Deadlift with Chains
  '4a606b22-7bef-57ad-895a-edad770f416f': 'chain_sumo',
  // Bench Press - Powerlifting
  'd5a2b317-111c-5ba5-8deb-d3ba4b5acbf7': 'power_bench',
  // Pin Presses
  '98927f60-189a-56f6-8e08-dfd40ad4ef39': 'pin_press',
  // Clean Deadlift
  '8ba8400f-1720-5b48-94d3-6c0ba9dd59cf': 'clean_deadlift',
  // Hang Clean - Below the Knees
  '6eaee8cb-e550-5e16-ac90-f060442606e9': 'hang_clean_low',
  // Hang Snatch - Below Knees
  'ae5d2e27-6a55-58cd-8b7b-3c9b4bdefe04': 'hang_snatch_low',
  // Muscle Snatch
  '944195ae-7dbd-54e8-826e-54ac06268d5b': 'muscle_snatch',
  // Power Clean from Blocks
  '5c2e253d-478f-54e2-8eff-d3fa76d32a37': 'block_power_clean',
  // Power Snatch from Blocks
  'ab392f58-f6b6-52ab-a2c4-1fd140decfc9': 'block_power_snatch',
  // Clean from Blocks
  '85adef9c-3dd4-5910-b3a5-4ba65b697257': 'block_clean',
  // Snatch from Blocks
  'f2546e68-ada2-5ba4-b2df-dcb258686ebb': 'block_snatch',
  // Snatch Balance
  '561fc5bc-718a-5a3c-b255-a71a427783b3': 'snatch_balance',
  // Squat Jerk
  '89856307-f88a-5a72-8f8a-050765886998': 'squat_jerk',
  // Jerk Balance
  'd9c79a49-6948-5897-8368-3ff7612f2d82': 'jerk_balance',
  // Jerk Dip Squat
  'ae1676e9-1a18-553a-8c45-b69c042ee0c7': 'jerk_dip_squat',
  // Split Clean
  'dd60c6e7-bdeb-51e7-acf6-ef331cf26da9': 'split_clean',
  // Split Snatch
  '38bb5894-f144-5c37-a74d-b9fee90207f0': 'split_snatch',
  // One Arm Floor Press
  '06c7063c-ebc6-50e1-8520-23193cc42dc8': 'one_arm_barbell_floor_press',
  // Elevated Back Lunge
  '0ceae779-0550-571a-a261-767ea850cb63': 'elevated_back_lunge',
  // Barbell Incline Shoulder Raise
  '8a5dcfc4-7c55-5b21-9de5-fac219bbfc29': 'incline_shoulder_raise',
  // Smith Incline Shoulder Raise
  'ea1b512e-aa5e-5532-919c-84a5f9c60856': 'smith_incline_raise',
  // Dumbbell Incline Shoulder Raise
  'c5e2b7cc-1844-5d0f-96e8-731793a2adc4': 'db_incline_raise',
  // Front Raise And Pullover
  '27e71777-8f23-5d52-8776-3053b65f3829': 'front_raise_pullover',
  // Wide-Grip Decline Barbell Pullover
  'a66d3dc0-eafd-5ea0-86dc-204528121d6e': 'decline_pullover',
  // Straight Raises on Incline Bench
  '084f7020-82a3-586a-b4a1-57c9943ca89e': 'incline_straight_raise',
  // Kneeling Squat
  '5fe7a2b2-7a1f-5747-b1fb-2db825e23ec1': 'kneeling_squat',
  // Landmine Linear Jammer
  '50263e60-d0d8-5ce3-974c-ffc9ec8d241a': 'landmine_jammer',
  // Lying High Bench Barbell Curl
  'febe6daa-7df2-5c8f-822f-f3c815699728': 'high_bench_curl',
  // Lying Cambered Barbell Row
  '3dd75829-9957-531a-bda8-d0f339615c5c': 'cambered_row',
  // Barbell Curls Lying Against An Incline
  '057f09e9-3ab4-596a-a457-4a96e4c7149c': 'incline_lying_curl',
  // Lying Close-Grip Barbell Triceps Extension Behind The Head
  'bed88b14-0487-5ccd-9ccc-113602aaf679': 'behind_head_extension',
  // Lying Close-Grip Barbell Triceps Press To Chin
  '71713bd7-bbc4-5cb6-a73f-9cf9a5382fb0': 'press_to_chin',
  // Bradford/Rocky Presses
  '6b69a41f-3438-5a4d-b8b2-d69e67651422': 'seated_bradford',
  // Alternating Hang Clean
  '729b33c8-6d49-5f5e-b7e6-a4ea2a51e1e1': 'alternating_hang_clean',
  // Alternating Kettlebell Press
  'c8660663-f630-50a5-b898-4d9a564e1056': 'alternating_kb_press',
  // Double Kettlebell Push Press
  'b0632ef8-6ee4-552c-975f-84484a413c04': 'double_kb_push_press',
  // Double Kettlebell Jerk
  '5f47975f-88d7-568f-b9ab-aec5fab5af3a': 'double_kb_jerk',
  // One-Arm Kettlebell Jerk
  'd062e902-55e2-5bbf-9391-7b0d7936ffdf': 'one_arm_kb_jerk',
  // One-Arm Kettlebell Clean and Jerk
  '78b824ca-afdb-529f-9c7c-1b26e5eda62c': 'one_arm_kb_clean_jerk',
  // Double Kettlebell Snatch
  'a349a412-a83a-5086-978f-225a5598b89b': 'double_kb_snatch',
  // Two-Arm Kettlebell Clean
  '892895bb-6b72-5826-805f-ff3e49a60061': 'two_arm_kb_clean',
  // Kettlebell Dead Clean
  'ccad1a90-3e50-58be-8199-7df834e55217': 'kb_dead_clean',
  // Kettlebell Hang Clean
  'dc62e402-29ad-5cab-b7e2-3f7653eebd2e': 'kb_hang_clean',
  // One-Arm Kettlebell Military Press To The Side
  'c150a333-45aa-58c2-a553-0b998a105cbc': 'kb_side_press',
  // One-Arm Kettlebell Split Jerk
  '4c67f606-9e98-51f3-be5a-4bd074dbe56b': 'one_arm_kb_split_jerk',
  // One-Arm Overhead Kettlebell Squats
  '06296525-bcd3-506c-928f-38e1d8688868': 'kb_overhead_squat',
  // Kettlebell Windmill
  'aadf36f1-5312-573b-91ce-6e88de5fdda7': 'kb_windmill',
  // Dumbbell Lying Rear Lateral Raise
  '54646e57-7714-576a-b4f2-4b26702cc8d1': 'lying_rear_lateral',
  // Dumbbell Seated One-Leg Calf Raise
  'a5e20032-24d3-561a-b863-ed5116d93f7f': 'one_leg_seated_calf',
  // Iron Cross
  '7705ac5e-f59a-52d3-b8d0-c8bdf517ffde': 'iron_cross',
  // Middle Back Shrug
  'a77efb1d-25cf-5ca5-a770-6dd529108703': 'middle_back_shrug',
  // Power Partials
  '63a6e175-8dba-5954-8ada-e8533ccab660': 'power_partials',
  // Seated Bent-Over One-Arm Dumbbell Triceps Extension
  '3d82ba49-91cd-5047-a97b-01ce997f710d': 'one_arm_seated_kickback',
  // Seated One-Arm Dumbbell Palms-Up Wrist Curl
  '44c48d7c-9333-569e-ae8e-259ed9003dc0': 'one_arm_wrist_curl',
  // Seated One-Arm Dumbbell Palms-Down Wrist Curl
  '8b91108b-d5a8-564f-a1e4-8bf9b34d2eec': 'one_arm_reverse_wrist',
  // See-Saw Press (Alternating Side Press)
  '4a781115-634b-552f-ab91-64ef55b600d8': 'seesaw_press',
  // Standing Dumbbell Straight-Arm Front Delt Raise Above Head
  'ced5c3c9-fae9-5ce8-b145-e46481a4e4e7': 'db_straight_raise',
  // Vertical Swing
  'b090e84a-a0f1-5d72-b9f2-4360ae719542': 'vertical_swing',
  // Cable Deadlifts
  '9d6f26f5-b503-5554-bb03-952b2f73c80a': 'cable_deadlift',
  // Cable Incline Pushdown
  '20a6b2e3-3fd7-5052-a0f4-c13791ced854': 'cable_incline_pushdown',
  // Pallof Press With Rotation
  '7efd47cc-933f-5ea9-afc0-bb9f8fd60467': 'pallof_rotation',
  // One-Arm High-Pulley Cable Side Bends
  '624ac5ce-b424-534f-9d30-07b2a3f7d962': 'high_pulley_side_bend',
  // Narrow Stance Hack Squats
  'e3c61b89-2cf6-5f72-8520-d00400cf0de1': 'narrow_hack_squat',
  // Smith Machine Reverse Calf Raises
  '8fa20ffd-be0f-5ae7-abac-07792ce90b4a': 'smith_reverse_calf',
  // Internal Rotation with Band
  'd8e3dae3-22e4-5e7f-b9a4-7078aa81bb75': 'band_internal_rotation',
  // Back Flyes - With Bands
  'b8a77d3a-1316-53b9-b4d1-6a1e76ed6513': 'band_back_fly',
  // Calf Raises - With Bands
  '0b30b92a-c46f-56b8-9e2c-2a2c9d0601e7': 'band_calf_raise',
  // Hip Extension with Bands
  '33cd33b5-768f-5f56-af50-765fab96bc09': 'band_hip_extension',
  // Svend Press
  'ac912649-f4a7-5962-a70b-4fb5cebda0c8': 'svend_press',
  // Chain Press
  'dda340ea-87e7-5cbd-b47d-7c71d16f136a': 'chain_press',
  // Knee Tuck Jump
  '253168d5-8f66-5723-b1e5-585b7949af1a': 'knee_tuck_jump',
  // Rocket Jump
  '2b5681b0-9e29-5679-9eec-9abfe2ede7b3': 'rocket_jump',
  // Speed Squats
  '407a6080-7f59-57af-9b02-d51c4965b2ff': 'squat',
  // Olympic Squat
  '416e9bd2-6072-5ed9-981c-22f0838c7044': 'full_squat',
  // Clean Shrug
  'dd3cf4a4-f33c-5fb9-a395-58ee0f13e132': 'barbell_shrug',
  // Lying Triceps Press
  'aeedc18a-ce6f-507f-a060-c31e87ef7ebc': 'skullcrusher',
  // Seated Two-Arm Palms-Up Low-Pulley Wrist Curl
  '027e71da-3687-579d-a573-b0f44a3a9eb8': 'cable_wrist_curl',
  // Two-Arm Kettlebell Jerk
  '708d0473-9faa-5834-80be-bbe86baa22df': 'double_kb_jerk',
  // Double Kettlebell Alternating Hang Clean
  '67b2c0d5-b2af-5dc5-b51e-5e58550d3eef': 'alternating_hang_clean',
  // Speed Box Squat
  '4bcce60e-144c-5ba8-8e2e-edc155fcd282': 'band_box_squat',
  // Standing One-Arm Dumbbell Triceps Extension
  'd7c591de-beee-5b72-8f3e-9c9d35aff7d0': 'one_arm_extension',
  // Low Cable Triceps Extension
  'd6dd7ba6-2177-5878-b503-14e86b111393': 'cable_lying_extension',
  // Heaving Snatch Balance
  '87f58fd9-fd33-5eeb-8073-80e4ee8a2de0': 'snatch_balance',
  // Flexor Incline Dumbbell Curls
  '0e20d8ea-1336-5960-a41d-bae727aa4569': 'incline_curl',
  // Ring Dips
  'ce234c20-95f0-5fa3-b4ab-db4bd9dc905c': 'ring_dip',
  // Muscle Up
  '92191f7d-a5ad-5d09-9502-47a2bb701678': 'muscle_up',
  // Suspended Push-Up
  '22d5414a-6ae2-5987-83df-538e29103db9': 'ring_pushup',
  // Suspended Fallout
  '7725d3d5-861a-5f09-81c4-fe43713c1760': 'ring_fallout',
  // Suspended Reverse Crunch
  '7bc69c85-66da-5fb4-8a1b-32e9a911b4e7': 'ring_reverse_crunch',
  // Suspended Split Squat
  'e6999a6e-52b2-5398-9412-266428cd79b4': 'ring_split_squat',
  // One Arm Chin-Up
  'f36dbbf5-6757-5fbc-b46c-9ad9a4801701': 'one_arm_chin',
  // Side To Side Chins
  'fe625298-ba32-57ba-be26-c03641a77b36': 'side_to_side_chin',
  // Gironda Sternum Chins
  'dc3d5092-4e03-5c26-a07c-2894e1c9f54e': 'sternum_chin',
  // Gorilla Chin/Crunch
  '4ba52274-36ac-5ea4-9023-ef4c354a859a': 'gorilla_chin',
  // Rocky Pull-Ups/Pulldowns
  'b64ef87d-60e2-5141-ba1a-3a02b6a21f32': 'rocky_pullup',
  // Body-Up
  '968db27a-cfe8-5fee-bdde-a6821cfdcd24': 'body_up',
  // Body Tricep Press
  '4f87fd2a-9bc1-533c-b074-39fbbe153e51': 'body_tricep_press',
  // Bodyweight Flyes
  '342a801e-fba2-582f-be25-38c65c2e40bd': 'bodyweight_fly',
  // Push Up to Side Plank
  'b1670174-ed8f-5df4-a50c-20a773c114d2': 'side_plank_pushup',
  // Incline Push-Up Reverse Grip
  '689cd7c5-cc07-54b8-b3ca-3045a70b1284': 'reverse_grip_pushup',
  // Close-Grip Push-Up off of a Dumbbell
  '7892af1a-5ba6-5109-ac6f-f11e4a8bc1db': 'dumbbell_pushup',
  // Isometric Wipers
  '1c67f769-d0ee-581b-a7eb-e9e5d1546d08': 'iso_wiper',
  // Glute Ham Raise
  '1831caf1-ab12-5377-a3d3-42fe680a932e': 'glute_ham_raise',
  // Reverse Hyperextension
  'c93cdcdd-6d1e-501c-9475-fa46e0ff51ac': 'reverse_hyper',
  // Hyperextensions With No Hyperextension Bench
  '7d325e9e-aee7-56ba-acd1-b335541ceb14': 'floor_hyper',
  // Weighted Ball Hyperextension
  '52b910b5-58ef-5925-a2ca-e8cffdecc861': 'ball_hyper',
  // Weighted Squat
  '7bf2786e-f729-5781-a7bd-be084c294426': 'belt_squat',
  // Weighted Sissy Squat
  '5183c2a9-4abd-5190-a23d-f2212eb1fc92': 'sissy_squat',
  // Crossover Reverse Lunge
  '13749386-8c34-5323-9745-a0b3a6fc17b7': 'crossover_lunge',
  // Step-up with Knee Raise
  '6902045e-d81d-5ee8-9cd8-0731727c84db': 'step_up_knee',
  // Single-Leg High Box Squat
  '4d88811f-4f9e-54df-ba42-6bb7d14d16d7': 'single_leg_box_squat',
  // Chair Squat
  'f81a3e50-92f6-5e97-a35d-bc37a150c436': 'chair_squat',
  // Frankenstein Squat
  '3b8b4438-e750-5fd8-9ba3-68d729a61f33': 'frankenstein_squat',
  // Jefferson Squats
  '9f6e3b5a-ae54-560a-8ae6-8cf6b98ba0f4': 'jefferson_squat',
  // Squat with Plate Movers
  'cdaf5a3c-45fa-5768-8d9f-2e8f2aef30f0': 'plate_mover_squat',
  // Smith Machine Pistol Squat
  '264c55c4-5e30-5212-b1aa-f3645246b4c6': 'smith_pistol',
  // Smith Machine Hip Raise
  'fb43bc1c-8f79-5f80-896d-791eb950b53f': 'smith_hip_raise',
  // Smith Machine Leg Press
  'f232a503-3289-5d19-b18d-e47d3f475998': 'smith_leg_press',
  // Smith Machine One-Arm Upright Row
  'b962bc9e-179c-5d8a-bc0d-2bb520afddef': 'smith_one_arm_upright',
  // Smith Machine Hang Power Clean
  '94786edb-5524-5324-8376-a7c7c467f068': 'smith_power_clean',
  // Lying Machine Squat
  '1e585750-0cac-53a5-9e74-e1e2dd0b312b': 'lying_machine_squat',
  // Leverage Deadlift
  '5f33a6f4-0f12-5c7f-a9ae-c19d0045c075': 'leverage_deadlift',
  // Leverage Shrug
  '41a55ec5-82e4-5d48-af04-d8431071e052': 'leverage_shrug',
  // Standing Leg Curl
  '972a96c6-589f-56ac-9c80-fd49074778ce': 'standing_leg_curl',
  // Calf Raise On A Dumbbell
  '25ef803c-e1d5-531c-8a1a-064ed0bd4944': 'dumbbell_foot_calf',
  // Donkey Calf Raises
  'cc8dc5c4-8ad8-5dea-8dd1-176577d5b274': 'donkey_calf',
  // Rocking Standing Calf Raise
  'c9872582-a28f-53d1-9937-8b0db1b70319': 'rocking_calf',
  // Good Morning off Pins
  '7516c8ed-c9d4-5fa7-8386-1debb0590b04': 'good_morning_pins',
  // Hanging Bar Good Morning
  '4d603178-5a6a-59f3-9c8a-0dfb359a1ef8': 'hanging_good_morning',
  // One-Arm Side Deadlift
  '9e611ea6-b65b-5b74-bf6e-0fab59da59bd': 'one_arm_side_deadlift',
  // Leg Lift
  '085224ed-860a-59d5-9374-7320ff0eea7b': 'leg_lift',
  // Side Leg Raises
  'fc8422c2-76ec-599e-b6a2-ed067a6a65e8': 'side_leg_raise',
  // Front Leg Raises
  '83855790-d0b3-5030-8435-9c16754ba751': 'front_leg_raise',
  // Rear Leg Raises
  '60352db1-2e92-5ffd-b3d3-1083f9abcba3': 'rear_leg_raise',
  // Bottoms Up
  '52028324-4964-5eac-9971-1fc63eb342a8': 'bottoms_up',
  // Cocoons
  'aebbebd8-6f62-5868-b4cf-450ea2dc6d10': 'cocoon',
  // Decline Reverse Crunch
  '1f436770-acf3-59e2-83bd-b935a976faf1': 'decline_reverse_crunch',
  // Frog Sit-Ups
  'de9633ab-e8cd-5476-bb90-1e60ac270b00': 'frog_situp',
  // Lower Back Curl
  '088ded7e-bc23-5e5a-9628-c94a954fb44d': 'lower_back_curl',
  // Oblique Crunches - On The Floor
  'e06f8a18-d360-56f5-b883-2c55a48e3efe': 'side_floor_crunch',
  // Side Jackknife
  '30c60d68-234e-5a66-a9ca-3add13751f55': 'side_jackknife',
  // Otis-Up
  'ff36f5ba-4b42-577b-9d54-c421d7b768a7': 'otis_up',
  // Press Sit-Up
  '952f53e5-0ad2-5275-bddd-03ccd22180d4': 'press_situp',
  // Weighted Sit-Ups - With Bands
  '48cf1835-bd71-53bd-946f-941c79f96ad1': 'band_situp',
  // Spider Crawl
  '08d003bc-f8a2-58da-838f-ec216015e76a': 'spider_crawl',
  // Butt-Ups
  '3dd07d21-e8ed-54b9-85f2-71a78da5dbf8': 'butt_up',
  // Barbell Ab Rollout
  'ea7c08f6-2e51-51e4-8688-7d156d1f1a99': 'standing_rollout',
  // Barbell Rollout from Bench
  'cc1d1800-2d14-5ac0-9ffb-9defa2b236a4': 'bench_rollout',
  // Cable Russian Twists
  '5d340021-a1b9-5ac2-ac89-f9f2278a3ba0': 'cable_ball_twist',
  // Cable Judo Flip
  '98c4a8f4-f245-52d5-a157-f79810c00d20': 'judo_flip',
  // Pelvic Tilt Into Bridge
  'b5520c46-5520-5405-b863-f40086c22a4e': 'pelvic_tilt_bridge',
  // Torso Rotation
  '9799e582-34da-5108-9941-0f2035c25eed': 'ball_torso_rotation',
  // Weighted Ball Side Bend
  'e8691444-b6b3-5fc4-9606-d38397b44db1': 'ball_side_bend',
  // Kettlebell Figure 8
  '28205003-a2f2-598a-875a-0c047813b48d': 'kb_figure8',
  // Kettlebell Halo
  '3424919d-4139-520d-b324-3e244cca5e42': 'kb_halo',
  // Kettlebell Halo with Overhead Extension
  'f20f8339-e574-5fb2-8fb7-0188e7cacaa3': 'kb_halo_extension',
  // Kettlebell Overhead Triceps Extension
  'cb9666c6-808a-5c09-83ae-aa290be09971': 'kb_overhead_extension',
  // Kettlebell Pirate Ships
  'aeab6832-2636-5ad4-ae3e-9b13916b8ba5': 'kb_pirate_ship',
  // Double Kettlebell Windmill
  '3659feae-ee8f-5468-9f0d-498ab295ff10': 'double_kb_windmill',
  // Advanced Kettlebell Windmill
  '4a4b9c80-f671-5830-9a8c-d0a452718298': 'advanced_kb_windmill',
  // Bent Press
  '0d5ac253-5120-5db3-be11-e64472464d46': 'bent_press',
  // One-Arm Kettlebell Para Press
  '2da346d7-1032-5932-a9ac-3dfea8f49dae': 'kb_para_press',
  // One-Arm Kettlebell Split Snatch
  '3d2eaa2d-48ab-5ca6-b432-48ef375caa84': 'kb_split_snatch',
  // Bottoms-Up Clean From The Hang Position
  'a2d6e727-5fea-55e3-bc33-4d6966d57116': 'bottoms_up_clean',
  // Extended Range One-Arm Kettlebell Floor Press
  '561cc0b4-4f81-5226-8147-65a589481c19': 'extended_floor_press',
  // Leg-Over Floor Press
  '73573b57-6e78-5156-9f74-db8404227a58': 'leg_over_floor_press',
  // External Rotation
  '6ce18916-06a6-5d23-8209-c00567d69ba3': 'lying_external_rotation',
  // Dumbbell Lying Supination
  'b6e62b21-6723-50b0-afc0-fd00427a8d79': 'lying_supination',
  // Dumbbell Lying Pronation
  'a79e4e3e-547b-5376-8e54-62a3bb206761': 'lying_pronation',
  // Lying One-Arm Lateral Raise
  '23145701-5016-575c-809d-d21a16a1cb66': 'lying_one_arm_lateral',
  // Dumbbell Lying One-Arm Rear Lateral Raise
  '5d316869-1f9e-59c8-bad6-f5686778361e': 'lying_one_arm_rear',
  // Dumbbell Tricep Extension -Pronated Grip
  '5f7dec4d-be25-5f0d-88c9-84f4594a1b3a': 'pronated_db_extension',
  // One Arm Pronated Dumbbell Triceps Extension
  '00b80ad8-4f9c-565b-8510-8d830623a6fc': 'one_arm_pronated_extension',
  // One Arm Supinated Dumbbell Triceps Extension
  '7a05cfcf-8442-5d81-916a-a33fcc68255c': 'one_arm_supinated_extension',
  // One-Arm Incline Lateral Raise
  '36fc28ab-3489-5481-bd9e-2c21d1a6f15d': 'one_arm_incline_lateral',
  // Bent Over Dumbbell Rear Delt Raise With Head On Bench
  'f7978f2b-e37a-5f61-b7af-5fb9e46a61df': 'head_on_bench_rear',
  // Reverse Flyes With External Rotation
  '51d940bf-79f3-50bc-af5b-f3e389d3c2fe': 'external_rotation_fly',
  // Standing One-Arm Dumbbell Curl Over Incline Bench
  '17297b43-324d-5aa9-aa80-ddeaf2f02f43': 'over_bench_curl',
  // Board Press
  'f74cfd42-9100-54f0-834b-42c22fbcfa24': 'board_press',
  // Decline Close-Grip Bench To Skull Crusher
  'a7324885-85cc-56d7-8477-3d8ff854a268': 'decline_press_skull',
  // Anti-Gravity Press
  'ba397058-0fc9-5ce5-96eb-2c68d7228306': 'anti_gravity_press',
  // Car Drivers
  '222bb775-a54a-5334-a464-1978460a5322': 'car_driver',
  // Seated Close-Grip Concentration Barbell Curl
  '10a61495-9efe-5b73-9f36-b01372210c52': 'barbell_concentration',
  // Straight Bar Bench Mid Rows
  '6c9c2513-c2ed-59ff-9717-4c5851545711': 'bench_mid_row',
  // Wrist Rotations with Straight Bar
  '485585e2-540d-5ed3-bc90-3453d81b6ffb': 'straight_bar_wrist_rotation',
  // Close-Grip EZ-Bar Curl with Band
  '0b14658d-d979-5d92-a5c9-38f0b8239157': 'band_ez_curl',
  // Speed Band Overhead Triceps
  '871be512-8f50-5a42-bb86-687f5b514f3c': 'speed_band_triceps',
  // Reverse Plate Curls
  '60293171-6004-5323-977d-bddb79d9667c': 'reverse_plate_curl',
  // Wrist Roller
  'd97c082b-4e19-57b1-8874-bed877c0fb90': 'wrist_roller',
  // Seated Head Harness Neck Resistance
  '233a6201-f53d-5839-bccf-a3f1a3a8a2e4': 'neck_harness',
  // Lying Face Down Plate Neck Resistance
  'fcb3fb3a-3f14-586b-b672-3efe47d7052c': 'neck_plate_down',
  // Lying Face Up Plate Neck Resistance
  'f4dcd085-d991-568e-bce8-42724f605e0a': 'neck_plate_up',
  // Shoulder Raise
  '7db031ea-acf6-5e40-8b08-17ebf8f4eda1': 'shoulder_raise',
  // Elevated Cable Rows
  'a4ceb28a-55c8-5e07-9b05-5fae8d8b240e': 'elevated_cable_row',
  // Low Pulley Row To Neck
  '5205b593-e0d3-5080-a515-5ccc914134a5': 'low_row_neck',
  // Kneeling Cable Triceps Extension
  '2a014a8a-03ad-5f58-8c23-cdf5fb448ad4': 'kneeling_cable_extension',
  // Lying Close-Grip Bar Curl On High Pulley
  '5b594e23-4aef-5614-8167-73f5561ef8ed': 'high_pulley_lying_curl',
  // Chain Handle Extension
  'a0f16f5e-fd1c-586e-b4b3-9d6688bf888f': 'chain_extension',
  // Band Good Morning (Pull Through)
  '4f305b16-b15f-53ec-b121-54522b63e023': 'band_neck_good_morning',
  // Band Hip Adductions
  '1aa2a274-e544-53d9-aca0-1a0b544e135b': 'band_hip_adduction',
  // Hip Flexion with Band
  '4d94e24c-59dd-5ee3-983e-a92283c1202d': 'band_hip_flexion',
  // Hip Lift with Band
  'f1a4797e-f5b9-5cc6-8f66-2db5f5f71d5d': 'band_hip_lift',
  // Seated Band Hamstring Curl
  '72d3e632-ddc2-55f3-b925-41f0bcb35ae6': 'seated_band_leg_curl',
  // Monster Walk
  'c1f60c18-47be-569d-a876-17e85c5ac10d': 'monster_walk',
  // Axle Deadlift
  '1bb04a11-2fe8-546c-b559-6e51851cfc9e': 'deadlift',
  // Bent Over One-Arm Long Bar Row
  'd2b26870-e2d9-5078-a4b4-aded49898519': 'one_arm_bar_row',
  // Floor Glute-Ham Raise
  '290b6247-9fb1-52bd-8d8e-c4fa760722c6': 'nordic_curl',
  // Janda Sit-Up
  'a98a182f-5555-5c8e-af9e-aed922afa66b': 'situp',
  // Calf Press
  '962d62b9-ce37-59c2-be4d-ccb5ad794d30': 'leg_press_calf',
  // Lying Rear Delt Raise
  '39e98add-0742-5d42-988e-c3f0d7d57fef': 'lying_rear_lateral',
  // Pushups (Close and Wide Hand Positions)
  'f4ab1094-a1d8-5201-b86c-516def508180': 'wide_pushup',
  // Sit Squats
  '0a89ff1f-768d-57f9-876d-39ce80995550': 'air_squat',
  // Ankle Circles
  '827d9e86-b297-560f-820b-c0f85a5518c1': 'ankle_circles',
  // Arm Circles
  '3c963b51-b246-58a9-aab3-7cfb689e9f7e': 'arm_circles',
  // Calf Stretch Hands Against Wall
  '73fefe05-9a06-5103-9135-64da1e98ae96': 'calf_wall_hands',
  // Calf Stretch Elbows Against Wall
  'ef0c2f8c-9d00-59bb-a354-d6fa9182b8e3': 'calf_wall_elbows',
  // Chest And Front Of Shoulder Stretch
  '236aa824-1d42-5f90-9ec3-4d2fba075930': 'chest_shoulder_stretch',
  // Round The World Shoulder Stretch
  '4e8b1bb8-15be-5a9d-bd7b-4246fb5a99fe': 'round_the_world',
  // Dynamic Back Stretch
  'f3ea9619-de06-52bd-aa14-649fd97fe64a': 'dynamic_back',
  // Dynamic Chest Stretch
  'c00aaa26-abc3-503c-92f5-de9e0c6b78ba': 'dynamic_chest',
  // Elbow Circles
  '2fc4de70-7d84-5634-b86b-cb0cd72145c8': 'elbow_circles',
  // Elbows Back
  'f5f693d6-49e3-562c-9e16-a916d2221402': 'elbows_back',
  // Knee Circles
  'aca0f4c6-8b6d-5ed9-947d-383676ccb577': 'knee_circles',
  // Middle Back Stretch
  'cbcd8f2c-81b0-5d02-bd86-8695c0e0bb21': 'middle_back_stretch',
  // One Arm Against Wall
  'b5cd74f1-dae5-59e4-a8f6-22db43a57707': 'lat_wall_stretch',
  // One Handed Hang
  '1528d9c9-3b5b-58b3-a4d5-9be493064847': 'one_handed_hang',
  // Overhead Stretch
  '785ec72c-db97-57a7-ac4b-143e85ba66cd': 'overhead_stretch',
  // Shoulder Circles
  '06383ffc-ec89-554f-a64c-dde5376f648f': 'shoulder_circles',
  // Shoulder Stretch
  'b1320178-56cf-5a44-b6ae-64dd1953d770': 'shoulder_stretch',
  // Side Neck Stretch
  '2d46a798-b73e-54f3-88c8-8c76011a0f5e': 'side_neck_stretch',
  // Side Wrist Pull
  'a41cd463-9323-5e7e-94f7-3945a7b9b5d5': 'side_wrist_pull',
  // Standing Biceps Stretch
  '9eb142c9-05c6-5d49-93e3-f6128fca7486': 'standing_biceps_stretch',
  // Standing Gastrocnemius Calf Stretch
  'aeb90e68-9ed7-51d5-9bd0-149d88833945': 'gastroc_step',
  // Standing Hamstring and Calf Stretch
  'cf30d0d4-c003-5dc9-bb94-ede7aafabd32': 'hamstring_calf_band',
  // Standing Hip Circles
  '23a714ec-82d6-53e7-b0cf-d804e16bf0e1': 'standing_hip_circles',
  // Standing Lateral Stretch
  '8e71baee-b1fe-5875-bb38-db891fec8d07': 'standing_lateral_stretch',
  // Standing Pelvic Tilt
  'acfa9ff2-6499-5309-9161-a69c53389fc1': 'pelvic_tilt',
  // Standing Soleus And Achilles Stretch
  'b50b8289-fa43-5bfd-9cca-cb3c966e5352': 'soleus_stretch',
  // Standing Toe Touches
  '4d47e8f2-19f4-5082-af62-0556a2e00f72': 'standing_toe_touch',
  // Stomach Vacuum
  'd86c87e7-f5be-5ab9-9e90-530e5a1364d8': 'stomach_vacuum',
  // Tricep Side Stretch
  '32194dc0-1fab-56de-9fe3-132a40978311': 'tricep_side_stretch',
  // Triceps Stretch
  '0b8e0e7a-61bf-5515-a8a2-36036f64d39f': 'triceps_stretch',
  // Upper Back Stretch
  '976c7a7f-41e7-55f9-82a1-f592e1fc25f7': 'upper_back_stretch',
  // Upward Stretch
  '83a06ec8-322b-589e-971b-4d4f634b4496': 'upward_stretch',
  // Wrist Circles
  '41e3456f-15ec-553b-a5de-35901319bd01': 'wrist_circles',
  // Isometric Chest Squeezes
  '9c92fcb2-f90a-5a16-a987-1e85108e86e2': 'chest_squeeze',
  // Isometric Neck Exercise - Front And Back
  '1f20256d-956c-53a8-81a0-693163ff0e8a': 'neck_front_back',
  // Isometric Neck Exercise - Sides
  'fb490531-c1d1-5cc0-ae76-e4fab929a463': 'neck_sides',
  // 90/90 Hamstring
  'a37d45f4-d5e6-52d7-92e2-11c9d35374f7': 'hamstring_9090',
  // Leg-Up Hamstring Stretch
  '0a8d6d0c-ecaa-5c96-96fb-32c62089c905': 'leg_up_hamstring',
  // Lying Hamstring
  'e61fa141-9dbd-5f8e-9364-dc340c7f87a0': 'lying_hamstring_partner',
  // Hamstring Stretch
  '8554085e-9c7e-5a9e-9b4d-e7298c87ef1a': 'hamstring_band',
  // Intermediate Groin Stretch
  'b0fe4c8b-d236-565b-9b7e-1790a0fd9cf4': 'groin_band',
  // IT Band and Glute Stretch
  '61218bf5-2b16-54ff-9f3a-baba8573f9ae': 'it_band_glute',
  // Knee Across The Body
  '72b5c479-265b-500b-8867-95c0830f2bf8': 'knee_across_body',
  // Lying Crossover
  '38a93a36-948a-5476-a146-8da4ba098d99': 'lying_crossover',
  // Windmills
  '82627f7c-e2b6-56c3-9102-00afd72850b5': 'windmills',
  // Hug Knees To Chest
  'edb52060-3840-576b-b6e9-7ecab1030c4d': 'hug_knees',
  // One Knee To Chest
  'eb588660-6a8d-5571-97a2-f1efd8b81f67': 'one_knee_to_chest',
  // Ankle On The Knee
  '3310bc5b-6e19-5848-aaa9-a83be5c95437': 'ankle_on_knee',
  // Lying Glute
  'caf680de-06dd-5859-974f-29f1e37d7232': 'lying_glute',
  // Adductor/Groin
  '04b93637-5dc6-5840-a762-3556cae85f1b': 'adductor_groin',
  // Lying Bent Leg Groin
  '194713c6-9c39-502e-93d6-d1d4363b7528': 'bent_leg_groin',
  // Platform Hamstring Slides
  '9962c56e-5f6f-5dd9-9cb1-0528ac10f525': 'hamstring_slide',
  // On Your Side Quad Stretch
  'e0c891aa-e817-50ff-be45-1d36f500739e': 'side_quad_stretch',
  // Quad Stretch
  '08ac76c6-86dc-5cd1-98e7-4216672a3cf6': 'quad_stretch_band',
  // Side Lying Groin Stretch
  '28bbad58-bebb-5ea1-9664-0e2a197575aa': 'side_groin_stretch',
  // Side-Lying Floor Stretch
  '0bdca46c-bb3f-510c-8fb7-a63d88f5ae75': 'side_floor_stretch',
  // Lying Prone Quadriceps
  '1e65e771-d299-577a-aae0-e28bc001f96a': 'prone_quad',
  // Prone Manual Hamstring
  '6013812a-adf3-5c4a-877f-99c64d0258d5': 'prone_manual_hamstring',
  // Intermediate Hip Flexor and Quad Stretch
  'd1c9af73-3d48-5eb9-9516-b95f4e38cc4e': 'hip_flexor_quad_band',
  // One Half Locust
  '8bbc2a21-fdec-5780-ab52-b2f8b1378bb1': 'one_half_locust',
  // Iron Crosses (stretch)
  '7d8961b3-483e-5356-966d-bd2999ee8887': 'iron_crosses',
  // On-Your-Back Quad Stretch
  '5ca36ed6-c7d4-5865-a58e-c0277cfa5e45': 'back_quad_stretch',
  // Quadriceps-SMR
  '8a0280d5-33a9-5d32-af92-f6e555cf0c68': 'smr_quads',
  // Adductor
  'b1e8ef1c-43c9-5660-b64c-01ebf2a19bca': 'smr_adductor',
  // Calves-SMR
  'a31d4717-549f-51b4-9bf8-fb6671c7a5c1': 'smr_calves',
  // Hamstring-SMR
  'f36fd7f8-869b-5a0e-9244-a49b0baf8c94': 'smr_hamstrings',
  // Piriformis-SMR
  '11dd9fc6-e6da-5d8e-8d19-d04edd8adade': 'smr_piriformis',
  // Lower Back-SMR
  'd489a139-132b-5633-86e6-88b9631204be': 'smr_lower_back',
  // Rhomboids-SMR
  '27d3456f-4db4-5210-b02d-9465b5fcc37d': 'smr_rhomboids',
  // Iliotibial Tract-SMR
  '5ae758f6-5a6f-5c6f-94ed-3bd5bb7e3c1b': 'smr_it_band',
  // Peroneals-SMR
  'ed1910bc-8471-58b6-a818-62b5dc0406d7': 'smr_peroneals',
  // Latissimus Dorsi-SMR
  '3c04cff5-107b-5b80-80e6-e4f41e9ce430': 'smr_lats',
  // Brachialis-SMR
  '314e4f52-e81a-5162-863b-79a392a31dd5': 'smr_brachialis',
  // Anterior Tibialis-SMR
  'f14beba4-2a37-5635-a664-e20dd601736b': 'smr_shin',
  // Foot-SMR
  '69c51b0c-14d6-513d-8892-eb3a3a9bfde5': 'smr_foot',
  // Neck-SMR
  '6a0d4329-0ac6-543c-a2ae-645eddb71a29': 'smr_neck',
  // Chin To Chest Stretch
  '9342a0e3-0d07-5252-bab4-90956ec271d0': 'chin_to_chest',
  // Dancer's Stretch
  'c32b24fe-4e8c-5c77-982d-0c69a9981c7b': 'dancer_stretch',
  // Peroneals Stretch
  '4ffcd599-f201-5720-ab8e-3ff2baf2d8ed': 'peroneals_stretch',
  // Posterior Tibialis Stretch
  'a8c96caa-a1c1-5973-aa5e-fe42d81a235a': 'posterior_tibialis_stretch',
  // Seated Calf Stretch
  'f9b13691-f8d5-5137-9231-d4e660796cd3': 'seated_calf_stretch',
  // Seated Hamstring and Calf Stretch
  'b02983b3-403d-5980-97f5-3182dd402d4c': 'hamstring_calf_seated',
  // Seated Hamstring
  '993398bc-6bc3-5d57-82c0-ef3b9d516649': 'seated_hamstring_partner',
  // Seated Floor Hamstring Stretch
  'c92bf642-dd6a-5a0f-9015-ded025f2b7d6': 'seated_floor_hamstring',
  // The Straddle
  '2a9dc1df-d500-5d3f-b0a7-131f7e11c8e0': 'straddle',
  // Upper Back-Leg Grab
  '463feb0d-022b-5c77-90a6-37f7f1d25be4': 'leg_grab_stretch',
  // Seated Overhead Stretch
  '20ef684e-08f6-5b6b-a626-6dc5087ae246': 'seated_overhead_stretch',
  // Groin and Back Stretch
  '00f036d6-4294-5e4c-89b4-8de7ef7a5d49': 'groin_back_stretch',
  // Hug A Ball
  'c321ab7b-47a2-5f66-bc11-46f31b9ff954': 'hug_a_ball',
  // Behind Head Chest Stretch
  '9818628d-9567-5930-b274-3122ab2a66f8': 'behind_head_chest',
  // Overhead Lat
  '32fca6ee-98f6-533e-9543-efbbe6bfd1f8': 'overhead_lat_partner',
  // Overhead Triceps
  '75f18bc0-c908-56f4-83f7-9a856b220ca0': 'overhead_triceps_partner',
  // Seated Biceps
  '87c6d7ea-2744-53e2-a8a0-382db8ced481': 'seated_biceps_partner',
  // Seated Front Deltoid
  'cf0c8c60-1173-5153-9fe7-788c0831562e': 'seated_front_deltoid',
  // Seated Glute
  '7682b4e2-4acc-5bfe-958b-03f8a9618630': 'seated_glute_partner',
  // Standing Towel Triceps Extension
  'a97ae850-2b53-5a66-92b8-cbb3805191a0': 'towel_triceps',
  // Cat Stretch
  '49cb9ff9-5bdc-5cd7-a4bc-47b9623f1447': 'cat_stretch',
  // Child's Pose
  '8b6732df-b500-5677-a138-4bf71a85facd': 'childs_pose',
  // Kneeling Forearm Stretch
  '0b57cdea-50f6-5189-9828-c8ff1af242be': 'kneeling_forearm_stretch',
  // Hip Circles (prone)
  'bb76a648-96bd-5c0a-a2a2-5af68499d95a': 'prone_hip_circles',
  // All Fours Quad Stretch
  'cb26bbad-ca4d-50ae-b27e-e3860378c55e': 'all_fours_quad',
  // Kneeling Hip Flexor
  '43048930-f8ae-55e1-a13b-41650c72b1b6': 'kneeling_hip_flexor',
  // Looking At Ceiling
  '18c67024-b2e8-55ae-bb78-eb5e69c18b38': 'looking_at_ceiling',
  // Kneeling Arm Drill
  '6ff1dc7b-d16f-53b2-8bc8-0257a15c608d': 'kneeling_arm_drill',
  // Groiners
  '7233804e-895a-5c07-a0d1-db7c8b31b7e7': 'groiners',
  // Inchworm
  'eabbf5fd-d4eb-507f-bfdb-c1d4e04be64e': 'inchworm',
  // Runner's Stretch
  '0c41cfd6-f1c7-5b6f-a4ed-5a1d9a7abe15': 'runners_stretch',
  // World's Greatest Stretch
  'f1a9358e-620b-5025-906a-17028cdfe40a': 'worlds_greatest',
  // Standing Hip Flexors
  'd0edc234-5c8e-5cb2-93e9-da394c62190d': 'standing_hip_flexors',
  // Standing Elevated Quad Stretch
  '458584f6-1b01-5455-ad23-b529bcecc684': 'elevated_quad_stretch',
  // Chair Leg Extended Stretch
  '1107982a-e9b2-504d-9055-9634d506bdb7': 'chair_leg_extended',
  // Chair Lower Back Stretch
  '0f2a93b8-8651-5a59-a472-0c6c628a1ebe': 'chair_lower_back',
  // Chair Upper Body Stretch
  'ef24988a-a941-53fa-8f42-a8e75d3e4ca9': 'chair_upper_body',
  // Spinal Stretch
  '70380a2c-4c01-541a-8fae-cd9e59b5a6a0': 'spinal_stretch',
  // Chest Stretch on Stability Ball
  '23103fe1-f7f3-51e9-b0d7-071f43782b9a': 'ball_chest_stretch',
  // Downward Facing Balance
  '5ab82f28-f3e8-50fb-b344-6c839c280fe3': 'downward_balance',
  // Pyramid
  'e88e6c03-e60d-5c52-9817-c51c3881191a': 'pyramid',
  // Front Cone Hops (or hurdle hops)
  '51bc6138-2287-5c82-8352-ebb4b0f49bb5': 'front_cone_hops',
  // Hurdle Hops
  'ae2fabc9-c097-56db-ad4a-a4920453b2b0': 'hurdle_hops',
  // Lateral Cone Hops
  '75c58384-f09a-5ac4-9d17-525358ddc415': 'lateral_cone_hops',
  // Side Hop-Sprint
  '1b6e25a8-92e9-5ae4-8f93-efa14542bb84': 'side_hop_sprint',
  // Single-Leg Hop Progression
  'a42dc5f4-ec7e-5e57-a335-2af6c4294967': 'single_leg_hop',
  // Single-Leg Lateral Hop
  'd0e21b8a-65d4-5546-ad87-218e89644bf1': 'single_leg_lateral_hop',
  // Double Leg Butt Kick
  '3bc388ad-66ce-5790-86ce-9def8efe728f': 'double_leg_butt_kick',
  // Single Leg Butt Kick
  '88062f15-8082-576c-8512-5c848e7ec554': 'single_leg_butt_kick',
  // Frog Hops
  'fb02600d-1e90-528a-81ff-f6595608b82a': 'frog_hops',
  // Standing Long Jump
  '5ee496c1-369b-5528-8eeb-15ca6f544c50': 'standing_long_jump',
  // Side Standing Long Jump
  '2f5aa641-7099-5697-815a-6e4318b9052b': 'side_long_jump',
  // Bench Jump
  '3e38fa1a-accd-50fb-abf5-f05bf1b257cf': 'bench_jump',
  // Front Box Jump
  'acdf913a-d6f0-551b-aed8-eed27cf3f304': 'front_box_jump',
  // Box Jump (Multiple Response)
  '8529fc8b-f924-5c14-8e8f-d8cfdd906565': 'box_jump_multi',
  // Lateral Box Jump
  'cdd89d9b-e7d7-5f0e-98cd-07b17b6f4abb': 'lateral_box_jump',
  // Linear Depth Jump
  '83be11b4-2579-5b83-9798-02afe9443578': 'linear_depth_jump',
  // Depth Jump Leap
  '2cee9e6e-4229-5bd7-8c3a-b952892afc99': 'depth_jump_leap',
  // Quick Leap
  '1e22b1c0-5aeb-51d9-be3f-b1894d005ad5': 'quick_leap',
  // Dumbbell Seated Box Jump
  '72392bb2-1f04-54ac-acfe-e0ddc3dd9302': 'db_seated_box_jump',
  // Scissors Jump
  'c4b48040-724c-53aa-ad2e-c1bd333eb50d': 'scissors_jump',
  // Split Jump
  '3895bf01-d3ba-5aea-83e4-10da63a67210': 'split_jump',
  // Split Squats
  '1dcb8d19-26d4-5e82-a270-510c09d370bc': 'split_squat_jumps',
  // Lunge Sprint
  '1225f8ee-cd8a-5a9c-8fcf-ebc7f68dd621': 'lunge_sprint',
  // Lateral Bound
  '816f7fbe-681f-5610-9bd0-f82ab8813d95': 'lateral_bound',
  // Alternate Leg Diagonal Bound
  '2d17131a-04a9-5e57-8b2e-a129c9101472': 'alternate_leg_bound',
  // Bench Sprint
  'e41f4921-cc55-5aa7-9dba-0c5818d89065': 'bench_sprint',
  // Single Leg Push-off
  '4b8b5ad7-8a58-51bd-877e-bef0156b9b07': 'single_leg_pushoff',
  // Single-Leg Stride Jump
  '290bcd0b-ca72-5943-8139-0400c9670c50': 'stride_jump',
  // Stride Jump Crossover
  '33868bfc-9cfa-55e8-b364-51b9c68c12d4': 'stride_jump_crossover',
  // Side to Side Box Shuffle
  '2454e52d-6f32-59e5-b6d4-90547cc19fc0': 'box_shuffle',
  // Box Skip
  '0e7768f6-103c-56c4-bf2c-e0a2a0775684': 'box_skip',
  // Kneeling Jump Squat
  '5f9b9eea-26a5-50c0-9f8a-be0e6aad15a6': 'kneeling_jump_squat',
  // Trail Running/Walking
  'cc786461-a8ac-5db9-ab19-fd36d424e51b': 'trail_running',
  // Moving Claw Series
  '9467eb28-0924-5abe-9f2e-36fd198c4a66': 'moving_claw',
  // Fast Skipping
  'cd6abd36-1021-5f03-a5fe-4fc721654b7d': 'fast_skipping',
  // Single-Cone Sprint Drill
  '5cb5285e-1024-554b-b2e6-df9c7b4ffab0': 'cone_sprint_drill',
  // Linear Acceleration Wall Drill
  '12e41924-d454-566b-9106-2cfd951f6988': 'wall_drill',
  // Linear 3-Part Start Technique
  'd99bc0d1-b55a-5763-8e52-57ea94de83b4': 'sprint_start',
  // Carioca Quick Step
  '9ae97937-8d3b-5dc2-9b4e-cd999cd5259c': 'carioca',
  // Wind Sprints
  '43218c3f-716b-54e6-a167-fa62cecb243c': 'wind_sprints',
  // Skating
  '0f1f859e-631a-54b9-afbb-fb4936b08392': 'skating',
  // Bicycling
  '3c93f5e7-8498-5397-8e51-720554afbc16': 'bicycling',
  // Recumbent Bike
  'a360ea83-0eee-5e2a-bf8e-c55dac453196': 'recumbent_bike',
  // Elliptical Trainer
  '13da4afa-dbc1-50f9-9415-c78ebc9f2401': 'elliptical',
  // Stairmaster
  'd4c03d19-2edf-5ff4-a32c-340447ac11fa': 'stairmaster',
  // Step Mill
  'dee830fc-4a29-501a-823f-0419b28317e7': 'step_mill',
  // Balance Board
  '69ca4e3b-11da-5acc-903b-415bf6289480': 'balance_board',
  // Medicine Ball Chest Pass
  '5fb6435e-c897-5921-9113-0b9bb019a895': 'med_chest_pass',
  // Return Push from Stance
  'f8adf7f7-3ab7-5c4c-960a-04decb533fbe': 'med_return_push',
  // Chest Push (single response)
  'abc1437b-0546-5074-a3fe-735313072f4a': 'med_kneeling_push',
  // Chest Push with Run Release
  '9ff94a95-f113-56e8-bfa5-56aee712c9a3': 'med_run_release',
  // Chest Push from 3 point stance
  '447ca496-0086-5dbd-a1ac-27e2fa7d5740': 'med_three_point',
  // Medicine Ball Scoop Throw
  'a6c619ed-c485-5560-b4dc-b624b086ed58': 'med_scoop_throw',
  // Backward Medicine Ball Throw
  'a9341ff9-54ef-5a68-a8fe-966433dbbb81': 'med_backward_throw',
  // Standing Two-Arm Overhead Throw
  '270b9ff7-85e8-554a-8eb5-14cb27746e64': 'med_overhead_throw',
  // Catch and Overhead Throw
  '598a7902-bcc7-59e1-8d5e-25a4bc41382f': 'med_catch_throw',
  // Overhead Slam
  'b7d2391d-1558-5535-bbf7-779827dceed3': 'med_slam',
  // One-Arm Medicine Ball Slam
  'bfbc09eb-2c97-5f72-af24-255931ee4cd5': 'med_one_arm_slam',
  // Medicine Ball Full Twist
  'd2321e26-6564-54a5-a056-6feb9baabf6c': 'med_full_twist',
  // Supine Chest Throw
  '1b2f4867-a551-5455-ac7d-5f78ab31bb57': 'med_supine_chest_throw',
  // Supine Two-Arm Overhead Throw
  '93f36b81-2d0e-5fc6-8f20-e6ea32bea332': 'med_supine_throw',
  // Supine One-Arm Overhead Throw
  '030c9aba-e2a3-5a97-87bd-03af7c55c3a5': 'med_supine_one_arm',
  // Atlas Stones
  'aa346896-264f-5ab5-baa7-d3560275e89e': 'atlas_stones',
  // Atlas Stone Trainer
  '917e4049-1663-526f-9b4e-ecfc8c365a6a': 'atlas_trainer',
  // Keg Load
  '38cc0ded-6950-5e10-a13f-5fce831a6954': 'keg_load',
  // Sandbag Load
  '634cccae-6b1e-514a-bfb6-a621abe8e06c': 'sandbag_load',
  // Car Deadlift
  '8f41c636-aa5d-5644-9786-61c3bcb7c252': 'car_deadlift',
  // Rickshaw Deadlift
  'e55a78a5-234a-5155-8abe-edc5bccfcc2c': 'rickshaw_deadlift',
  // Rickshaw Carry
  '6a2d8d63-d1d1-55f9-acc5-b4b984f4408b': 'rickshaw_carry',
  // Yoke Walk
  '4da67105-8d72-5e9c-8c62-09109f90a32a': 'yoke_walk',
  // Conan's Wheel
  '64bf2d98-2c7e-5616-8165-d60d6de3ac86': 'conans_wheel',
  // Sled Push
  '97b9686f-7808-5aa7-8c6a-cce7362b080a': 'sled_push',
  // Prowler Sprint
  '35316d3f-e381-5f86-a486-d0cd92564aad': 'prowler_sprint',
  // Sled Drag - Harness
  '7e7d9f15-66a3-52c8-92e3-12e693a33e37': 'sled_harness_drag',
  // Backward Drag
  'b2f26b76-1f4b-5130-96f9-e5cab4c57dd2': 'backward_drag',
  // Sled Overhead Backward Walk
  '97d91e49-26f2-55e6-a4b2-2d77cfd9e5fc': 'sled_overhead_walk',
  // Bear Crawl Sled Drags
  'f14392b1-4ecb-591d-903e-3d49ad4b9087': 'bear_crawl_sled',
  // Forward Drag with Press
  '1210727a-1a32-51bc-a77b-e4d6bcf407b9': 'forward_drag_press',
  // Sled Overhead Triceps Extension
  '37d6b860-bfbb-5bfb-8e23-90f1b2f25255': 'sled_overhead_triceps',
  // Sled Row
  '8c60e007-b1af-5fad-874f-48675e7bd067': 'sled_row',
  // Sled Reverse Flye
  'e758243f-f5fc-56b4-b7c5-9b1d88f0e233': 'sled_reverse_fly',
  // Heavy Bag Thrust
  'c02b9cfa-6d82-5b7b-a863-aa244e59d37b': 'heavy_bag_thrust',
  // Log Lift
  'b4ab06a2-341a-5584-8199-a17d8ef0b36b': 'log_lift',
  // Circus Bell
  'd23c666c-18b6-5736-ba67-338c028c1ac1': 'circus_bell',
  // Power Stairs
  'c9e0a7d6-7aec-52ff-b2cd-513a4ebef22a': 'power_stairs',
  // Sledgehammer Swings
  'c5084d4a-8907-5003-b655-c7b849c50315': 'sledgehammer',
  // Tire Flip
  '58506bc3-0c97-5243-82e0-b7e08e86f806': 'tire_flip',
  // Clock Push-Up
  '34603790-c4b1-5ec7-9f16-9f52882e7d74': 'clock_pushup',
  // Drop Push
  '658b24b8-1042-5c2d-a492-5109904715cf': 'drop_push',
  // Incline Push-Up Depth Jump
  '816bc1cf-b469-5911-8529-f5aecf62f11b': 'incline_depth_jump',
  // Plyo Kettlebell Pushups
  '4bf931ff-99e4-5565-9ec9-420c09a03fae': 'plyo_kb_pushup',
  // Bodyweight Mid Row
  'c0d02b20-25ff-580e-8fd0-8472b56fc3e9': 'bodyweight_mid_row',
  // London Bridges
  '01d61a91-03a1-5519-9e77-bb7ce939832b': 'london_bridges',
  // Rope Climb
  '04b5a5a5-6362-5b3a-b8e8-e644ce46e24c': 'rope_climb',
  // Battling Ropes
  '6799a610-599b-5188-a1e7-92e760f0f60a': 'battling_ropes',
  // Bosu Ball Cable Crunch With Side Bends
  'a347828d-64c9-5725-b143-bdbd0eebe379': 'bosu_cable_crunch',
  // Finger Curls
  'bd29daf8-99c2-591f-9dc6-39f49730931a': 'finger_curls',
  // Crucifix
  '57f73a9d-8500-5205-ae75-aa5543bf593a': 'crucifix',
  // Plate Pinch
  '9a591ae4-8942-5ee4-9ad7-c00367aba613': 'plate_pinch',
  // Standing Olympic Plate Hand Squeeze
  'f1d62c95-27e4-5dae-8905-9beb888a3a2d': 'plate_hand_squeeze',
  // Rack Delivery
  '341bf690-7bf9-59b0-bc3e-8d3fac72cf10': 'rack_delivery',
  // Kettlebell Pass Between The Legs
  '6151c6fb-69b9-5c8b-a5b7-dc6570b67670': 'kb_pass_legs',
  // Kettlebell Turkish Get-Up (Lunge style)
  '14d0ea11-e1bd-550b-a5dd-b28c64812b83': 'turkish_getup_lunge',
  // Kettlebell Turkish Get-Up (Squat style)
  '12ed4d98-5b74-55ef-88bf-f5b7a42b427e': 'turkish_getup_squat',
  // One-Arm Open Palm Kettlebell Clean
  '55b5f7d3-bfa2-50c8-873a-228446860943': 'one_arm_open_palm_clean',
  // Open Palm Kettlebell Clean
  '7bf08b72-1c69-5a58-8d97-8990927cd207': 'open_palm_clean',
  // Lunge Pass Through
  '968f8b3b-a5b3-5579-8dba-aed03b6d4403': 'lunge_pass_through',
  // Spell Caster
  '78bc1d10-cfe6-5632-8577-980442c0de56': 'spell_caster',
  // Kipping Muscle Up
  '40da7ef6-57b4-5264-b40a-08bb27fb7401': 'kipping_muscle_up',
  // Chest Push (multiple response)
  '5b44437f-1b46-56f1-bada-4e1ca90473d8': 'med_kneeling_push',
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
