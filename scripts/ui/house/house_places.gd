extends RefCounted
## «Дом Финна и Джейка»: what is where in the five places (house.gd plays them, house_walk.gd walks them).
## Everything is in the pixels of the place's picture ("size").
##
## The heights are real ones. Each place has its camera: "horizon" is the line of the picture the floor
## runs away to, "k" the size of an avatar per pixel below that line, so an avatar that stands on the
## floor at y is k * (y - horizon) big, near ones big, far ones small. A thing that is higher than the
## floor has a "lift": how many pixels of the picture its top is over the floor right under it. An avatar
## on top of it is as big as on that floor, and every jump is worked out from the lifts of its two ends.
##
##   zones     where one can roll: "poly"; "holes" what stands in it; "lift" the height; "on": the front part it is over
##   seats     a point on a thing: "at", "lift", "from" the point of a zone it is jumped onto from
##   links     the ways between zones: by a jump, or by boards ("rungs"); "gate": where one jumps off and comes down;
##             "via" this zone from "past" to what is left of "side", and back
##   seats     "edge": how far from "at" its front edge is: there one with legs sits, they hang down (house_limbs.gd);
##             "look": where the seat faces, radians: 0 to us, more to the right
##             "burns": at night it is too hot for long: they jump off and run in circles on this oval before it
##   exits     to the other places: "rungs" [x, y, floor line], "out" where it leaves the picture
##   fronts    what covers an avatar that is behind it, cut out of the picture by "poly"; "base" the line it
##             stands on (a number, or [x0, y0, x1, y1] for a thing that stands aslant)
##             "also": the foot of it for those who are in another zone that touches it
##   "under": the avatar on this way is under that front part; "top": over everything

const Masks = preload("res://scripts/ui/house/house_masks.gd")
const FAR := 99999.0

const STREET := {
	"size": Vector2(1920, 1080), "picture": "res://assets/house/street.jpg",
	"horizon": 737.0, "k": 0.262, "start": Vector2(1010, 1010), "focus": Vector2(880, 760),
	"zones": {"floor": {
		"poly": [Vector2(60, 1070), Vector2(330, 962), Vector2(480, 912), Vector2(640, 892), Vector2(840, 884), Vector2(846, 868), Vector2(884, 868), Vector2(900, 872),
			Vector2(960, 852), Vector2(1060, 846), Vector2(1190, 840), Vector2(1240, 852), Vector2(1300, 892), Vector2(1400, 936), Vector2(1490, 988), Vector2(1370, 1070)],
		"holes": [
			[Vector2(300, 900), Vector2(405, 900), Vector2(405, 948), Vector2(320, 956)], [Vector2(410, 880), Vector2(470, 880), Vector2(470, 934), Vector2(410, 930)],
			[Vector2(558, 950), Vector2(626, 950), Vector2(626, 984), Vector2(558, 984)], [Vector2(745, 950), Vector2(806, 950), Vector2(806, 982), Vector2(745, 982)],
			[Vector2(598, 1010), Vector2(640, 984), Vector2(745, 984), Vector2(772, 1008), Vector2(756, 1050), Vector2(650, 1058)],
			[Vector2(981.3, 897.5), Vector2(990.0, 887.5), Vector2(1012.5, 882.5), Vector2(1037.5, 878.0), Vector2(1062.5, 877.0), Vector2(1090.0, 880.0), Vector2(1115.0, 887.5), Vector2(1131.3, 895.5), Vector2(1155.0, 893.3), Vector2(1180.0, 894.3), Vector2(1195.0, 898.8), Vector2(1217.5, 897.5), Vector2(1237.5, 899.3), Vector2(1257.5, 907.0), Vector2(1272.5, 917.5), Vector2(1280.5, 927.5), Vector2(1278.8, 936.3), Vector2(1265.0, 945.0), Vector2(1230.0, 955.0), Vector2(1192.5, 958.8), Vector2(1165.0, 957.5), Vector2(1147.5, 952.5), Vector2(1139.5, 946.3), Vector2(1142.5, 940.0), Vector2(1130.0, 937.5), Vector2(1105.0, 934.5), Vector2(1092.5, 927.5), Vector2(1070.0, 925.5), Vector2(1030.0, 920.0), Vector2(1005.0, 913.8), Vector2(987.5, 905.5)],
			[Vector2(1150, 866), Vector2(1216, 866), Vector2(1214, 884), Vector2(1152, 884)]]},
		# one swims there: half of an avatar is under the water
		"pond": {"water": true, "poly": [Vector2(981.3, 897.5), Vector2(990.0, 887.5), Vector2(1012.5, 882.5), Vector2(1037.5, 878.0), Vector2(1062.5, 877.0), Vector2(1090.0, 880.0), Vector2(1115.0, 887.5), Vector2(1131.3, 895.5), Vector2(1155.0, 893.3), Vector2(1180.0, 894.3), Vector2(1195.0, 898.8), Vector2(1217.5, 897.5), Vector2(1237.5, 899.3), Vector2(1257.5, 907.0), Vector2(1272.5, 917.5), Vector2(1280.5, 927.5), Vector2(1278.8, 936.3), Vector2(1265.0, 945.0), Vector2(1230.0, 955.0), Vector2(1192.5, 958.8), Vector2(1165.0, 957.5), Vector2(1147.5, 952.5), Vector2(1139.5, 946.3), Vector2(1142.5, 940.0), Vector2(1130.0, 937.5), Vector2(1105.0, 934.5), Vector2(1092.5, 927.5), Vector2(1070.0, 925.5), Vector2(1030.0, 920.0), Vector2(1005.0, 913.8), Vector2(987.5, 905.5)]}},
	"links": [{"a": "floor", "b": "pond", "jump": true}],
	"seats": [
		{"id": "bench", "at": Vector2(1184, 866), "look": 0.35, "edge": Vector2(0, 3), "lift": 13.0, "zone": "floor", "from": Vector2(1110, 868), "on": "bench",
			"click": [Vector2(1145, 840), Vector2(1220, 840), Vector2(1220, 886), Vector2(1145, 886)]},
		{"id": "roof", "at": Vector2(684, 918), "look": 0.4, "edge": Vector2(0, 22), "lift": 102.0, "zone": "floor", "from": Vector2(820, 1030), "on": "feeder",
			"click": [Vector2(630, 932), Vector2(650, 885), Vector2(720, 885), Vector2(736, 930), Vector2(734, 990), Vector2(634, 990)]}],
	"exits": [{"id": "door", "to": "store", "at": "door", "kind": "fade", "zone": "floor", "foot": Vector2(866, 876), "out": [857, 858, 858], "door": true,
		"under": "door", "click": [[Vector2(822, 800), Vector2(870, 800), Vector2(884, 868), Vector2(836, 868)]], "glow": [[Vector2(827, 810), Vector2(864, 810), Vector2(875, 859), Vector2(841, 860)]],
		"way": 0.0, "land": Vector2(905, 925)},
		# from the bench into the round hole of the thing on the rope: it swings and throws us into the well (house_swing.gd);
		# we come out of it in the same place
		{"id": "swing", "to": "", "at": "", "kind": "show", "hidden": true, "zone": "floor", "foot": Vector2(1110, 868), "out": [1264, 748, 879], "under": "top",
			"click": [[Vector2(1255, 650), Vector2(1285, 650), Vector2(1290, 695), Vector2(1312, 730), Vector2(1308, 776), Vector2(1230, 776), Vector2(1226, 730), Vector2(1250, 695)]], "way": 0.0, "land": Vector2(432, 992)},
		# out of the game: over the hill on the right, past the edge of the picture (the arrow «Уйти», house.gd _ask_way)
		{"id": "away", "to": "", "at": "", "kind": "away", "hidden": true, "zone": "floor", "foot": Vector2(1474, 984), "out": [2050, 1000, 1000], "click": [], "way": 0.0, "land": Vector2(1440, 990)}],
	"swing": true,
	# the leaf turns on its left side; behind it the dark of the store
	"door": {"quad": [Vector2(828, 812), Vector2(864, 812), Vector2(874, 858), Vector2(841, 859)], "hinge": "left", "gap": Color(0.09, 0.04, 0.03), "base": 866.0, "wide": 0.42},
	"fronts": [
		{"id": "bench", "base": 881.0, "poly": [Vector2(1152, 866), Vector2(1160, 860), Vector2(1190, 859), Vector2(1212, 863), Vector2(1214, 870), Vector2(1205, 872), Vector2(1204, 881),
			Vector2(1196, 881), Vector2(1194, 873), Vector2(1168, 872), Vector2(1166, 880), Vector2(1158, 880), Vector2(1158, 870)]},
		{"id": "well", "base": 947.0, "poly": []},
		{"id": "bush_l", "base": 974.0, "poly": [Vector2(566, 930), Vector2(569, 910), Vector2(577, 898), Vector2(586, 896), Vector2(592, 903), Vector2(591, 921), Vector2(588, 934), Vector2(592, 925),
			Vector2(601, 920), Vector2(613, 928), Vector2(621, 946), Vector2(624, 962), Vector2(621, 970), Vector2(616, 969), Vector2(612, 978), Vector2(605, 978), Vector2(600, 967), Vector2(588, 968),
			Vector2(578, 966), Vector2(580, 976), Vector2(570, 979), Vector2(565, 970), Vector2(562, 958), Vector2(567, 951)]},
		{"id": "bush_r", "base": 974.0, "poly": [Vector2(755, 975), Vector2(755, 957), Vector2(761, 938), Vector2(771, 928), Vector2(782, 930), Vector2(785, 916), Vector2(794, 911), Vector2(802, 917),
			Vector2(804, 928), Vector2(796, 956), Vector2(786, 970), Vector2(776, 973), Vector2(768, 970), Vector2(767, 976)]},
		{"id": "feeder", "base": 1046.0, "poly": [Vector2(630, 931), Vector2(640, 918), Vector2(660, 908), Vector2(684, 904), Vector2(708, 907), Vector2(729, 917), Vector2(735, 926), Vector2(731, 934),
			Vector2(735, 971), Vector2(745, 981), Vector2(763, 995), Vector2(761, 1000), Vector2(750, 996), Vector2(735, 981), Vector2(720, 990), Vector2(750, 1032), Vector2(751, 1040), Vector2(742, 1046),
			Vector2(735, 1036), Vector2(713, 997), Vector2(709, 1019), Vector2(686, 1020), Vector2(673, 1001), Vector2(662, 1040), Vector2(660, 1053), Vector2(648, 1051), Vector2(656, 1038), Vector2(665, 999),
			Vector2(641, 992), Vector2(612, 1024), Vector2(606, 1032), Vector2(599, 1020), Vector2(631, 983)]}],
}

const STORE := {
	"size": Vector2(1672, 941), "picture": "res://assets/house/store.jpg",
	"horizon": 330.0, "k": 0.25, "start": Vector2(520, 800), "focus": Vector2(860, 560),
	"zones": {"floor": {
		"poly": [Vector2(60, 800), Vector2(110, 752), Vector2(240, 700), Vector2(350, 688), Vector2(440, 692), Vector2(600, 684), Vector2(740, 688), Vector2(800, 655), Vector2(905, 645), Vector2(965, 612),
			Vector2(1000, 594), Vector2(1055, 598), Vector2(1075, 668), Vector2(1200, 700), Vector2(1330, 712), Vector2(1352, 735), Vector2(1400, 775), Vector2(1450, 740), Vector2(1545, 742),
			Vector2(1575, 752), Vector2(1580, 850), Vector2(1660, 872), Vector2(1660, 932), Vector2(20, 932), Vector2(20, 830)],
		"holes": [[Vector2(1562, 780), Vector2(1672, 740), Vector2(1672, 842), Vector2(1600, 838), Vector2(1572, 820)]]}},
	"seats": [
		{"id": "toolbox", "at": Vector2(650, 608), "look": -0.35, "edge": Vector2(-4, 8), "lift": 44.0, "zone": "floor", "from": Vector2(660, 715), "click": [Vector2(610, 570), Vector2(690, 570), Vector2(690, 662), Vector2(610, 662)]},
		{"id": "computer", "at": Vector2(765, 535), "look": -0.7, "edge": Vector2(-20, 10), "lift": 105.0, "zone": "floor", "from": Vector2(800, 700), "click": [Vector2(704, 500), Vector2(826, 500), Vector2(826, 630), Vector2(714, 648)]},
		{"id": "chest", "at": Vector2(1026, 466), "look": 0.3, "edge": Vector2(0, 50), "lift": 112.0, "zone": "floor", "from": Vector2(1040, 615), "click": [Vector2(905, 440), Vector2(1100, 440), Vector2(1096, 575), Vector2(985, 578)]}],
	"exits": [
		{"id": "door", "to": "street", "at": "door", "kind": "fade", "zone": "floor", "foot": Vector2(150, 775), "out": [82, 706, 706], "door": true, "under": "door",
			"click": [[Vector2(43, 345), Vector2(220, 345), Vector2(220, 675), Vector2(43, 740)]], "glow": [[Vector2(70, 361), Vector2(216, 376), Vector2(198, 668), Vector2(43, 726)]], "way": 0.0,
			"land": Vector2(330, 800)},
		{"id": "ladder", "to": "kitchen", "at": "hole", "kind": "up", "zone": "floor", "foot": Vector2(1370, 800), "quick": 1.9, "under": "ladder",
			"rungs": [[1414, 656, 735], [1437, 600, 725], [1460, 539, 715], [1474, 494, 705], [1496, 430, 695], [1509, 381, 685], [1518, 353, 675], [1525, 320, 665], [1536, 282, 655]],
			"out": [1552, 128, 620],
			"click": [[Vector2(1335, 725), Vector2(1470, 370), Vector2(1400, 215), Vector2(1465, 110), Vector2(1660, 140), Vector2(1590, 300), Vector2(1430, 770), Vector2(1380, 775)]],
			"glow": [[Vector2(1514, 226), Vector2(1521, 230), Vector2(1517, 268), Vector2(1469, 480), Vector2(1430, 600), Vector2(1360, 716), Vector2(1349, 710), Vector2(1398, 600), Vector2(1450, 440), Vector2(1507, 250)],
				[Vector2(1577, 230), Vector2(1583, 236), Vector2(1572, 300), Vector2(1530, 450), Vector2(1484, 590), Vector2(1413, 752), Vector2(1398, 752), Vector2(1450, 620), Vector2(1510, 470), Vector2(1556, 300), Vector2(1569, 240)]],
			"way": 1.0, "land": Vector2(1230, 790)},
		# Jake throws up those who jump on his head (house_jake.gd)
		{"id": "jake", "to": "kitchen", "at": "jake", "kind": "up", "zone": "floor", "foot": Vector2(1075, 700), "out": [1552, 128, 620], "click": [], "glow": [], "way": 1.0, "land": Vector2(1100, 720)}],
	# the leaf turns on its right side; behind it the light of the street
	"door": {"quad": [Vector2(70, 361), Vector2(216, 376), Vector2(198, 668), Vector2(43, 726)], "hinge": "right", "gap": Color(0.72, 0.93, 0.62), "base": 740.0, "wide": 0.5},
	"jake": true,
	"fronts": [
		{"id": "wall", "solid": true, "base": 745.0, "poly": [Vector2(0, 330), Vector2(68, 352), Vector2(42, 727), Vector2(0, 742)]},
		{"id": "heap", "base": 832.0, "poly": [Vector2(1564, 790), Vector2(1571, 770), Vector2(1590, 751), Vector2(1612, 742), Vector2(1624, 720), Vector2(1645, 701), Vector2(1672, 692), Vector2(1672, 832),
			Vector2(1640, 838), Vector2(1605, 832), Vector2(1577, 815)]},
		{"id": "hatch", "base": FAR, "poly": [Vector2(1250, 0), Vector2(1672, 0), Vector2(1672, 262), Vector2(1586, 262), Vector2(1641, 153), Vector2(1474, 141), Vector2(1415, 229), Vector2(1250, 215)]}],
}

const KITCHEN := {
	"size": Vector2(1331, 742), "picture": "res://assets/house/kitchen.jpg",
	"horizon": 119.0, "k": 0.19, "start": Vector2(600, 620), "focus": Vector2(700, 380),
	"zones": {
		"floor": {
			"poly": [Vector2(130, 735), Vector2(130, 660), Vector2(215, 640), Vector2(310, 598), Vector2(385, 562), Vector2(455, 548), Vector2(520, 520), Vector2(625, 510), Vector2(690, 492), Vector2(900, 470),
				Vector2(925, 425), Vector2(962, 398), Vector2(985, 380), Vector2(1060, 386), Vector2(1118, 385), Vector2(1100, 455), Vector2(1092, 498), Vector2(1055, 540), Vector2(1072, 592), Vector2(1140, 652),
				Vector2(1320, 655), Vector2(1320, 735)],
			"holes": [[Vector2(690, 380), Vector2(905, 350), Vector2(915, 455), Vector2(765, 488), Vector2(695, 440)], [Vector2(1000, 412), Vector2(1052, 412), Vector2(1060, 446), Vector2(1036, 447), Vector2(1008, 430)]]},
		"table": {"lift": 78.0, "on": "table", "poly": [Vector2(715, 372), Vector2(735, 345), Vector2(800, 326), Vector2(865, 334), Vector2(890, 356), Vector2(870, 385), Vector2(790, 402), Vector2(735, 394)]}},
	"links": [{"a": "floor", "b": "table", "jump": true}],
	"seats": [
		{"id": "sofa1", "at": Vector2(648, 390), "look": 0.9, "edge": Vector2(0, 20), "lift": 62.0, "zone": "floor", "from": Vector2(670, 505), "round": 34.0},
		{"id": "sofa2", "at": Vector2(660, 338), "look": 0.8, "edge": Vector2(22, 8), "lift": 66.0, "zone": "table", "from": Vector2(735, 370), "round": 27.0},
		{"id": "sofa3", "at": Vector2(702, 306), "look": 0.55, "edge": Vector2(4, 16), "lift": 66.0, "zone": "table", "from": Vector2(745, 350), "round": 27.0},
		{"id": "sofa4", "at": Vector2(754, 290), "look": 0.35, "edge": Vector2(0, 10), "lift": 66.0, "zone": "table", "from": Vector2(775, 338), "round": 27.0},
		{"id": "sofa5", "at": Vector2(808, 287), "look": -0.2, "edge": Vector2(0, 9), "lift": 66.0, "zone": "table", "from": Vector2(805, 335), "round": 27.0},
		{"id": "sofa6", "at": Vector2(863, 292), "look": -0.4, "edge": Vector2(0, 8), "lift": 66.0, "zone": "table", "from": Vector2(850, 340), "round": 27.0},
		{"id": "sofa7", "at": Vector2(918, 322), "look": -0.4, "edge": Vector2(20, 29), "lift": 62.0, "zone": "floor", "from": Vector2(945, 428), "round": 32.0},
		# on its front edge, the lid stands open behind: from there one throws ice; "cold": in it, the lid is shut
		{"id": "cold", "at": Vector2(235, 590), "lift": 15.0, "zone": "floor", "from": Vector2(330, 625), "hidden": true, "click": []},
		{"id": "fridge", "at": Vector2(300, 478), "look": 0.45, "edge": Vector2(-4, 14), "lift": 97.0, "zone": "floor", "from": Vector2(330, 625), "on": "face",
			"click": [Vector2(110, 500), Vector2(290, 400), Vector2(350, 430), Vector2(365, 540), Vector2(190, 624), Vector2(106, 600)]}],
	"exits": [
		{"id": "hole", "to": "store", "at": "ladder", "kind": "down", "zone": "floor", "foot": Vector2(440, 566), "under": "edge", "rungs": [[394, 455, 430], [387, 480, 430]], "out": [383, 575, 430], "quick": 1.3,
			"click": [[Vector2(362, 545), Vector2(345, 425), Vector2(300, 400), Vector2(290, 310), Vector2(370, 285), Vector2(440, 470), Vector2(462, 488), Vector2(440, 520)]],
			"glow": [[Vector2(362, 480), Vector2(376, 428), Vector2(382, 432), Vector2(377, 456), Vector2(399, 451), Vector2(405, 425), Vector2(411, 428), Vector2(396, 486)]], "way": -1.0,
			"land": Vector2(500, 600)},
		{"id": "trunk", "to": "living", "at": "boards", "kind": "up", "zone": "floor", "foot": Vector2(560, 535), "quick": 1.5,
			"rungs": [[560, 414, 495], [548, 339, 485], [526, 284, 475], [551, 212, 465], [516, 155, 455], [510, 84, 445], [458, 14, 435]], "out": [470, -80, 430],
			"click": [[Vector2(455, 520), Vector2(440, 300), Vector2(400, 0), Vector2(515, 0), Vector2(560, 120), Vector2(590, 300), Vector2(620, 500)]],
			"glow": [[Vector2(526, 420), Vector2(533, 411), Vector2(588, 398), Vector2(594, 407), Vector2(590, 422), Vector2(532, 436)], [Vector2(513, 343), Vector2(520, 334), Vector2(575, 323), Vector2(581, 334), Vector2(578, 346), Vector2(520, 359)],
				[Vector2(494, 291), Vector2(500, 281), Vector2(550, 269), Vector2(556, 278), Vector2(551, 291), Vector2(499, 302)], [Vector2(521, 218), Vector2(527, 208), Vector2(573, 194), Vector2(580, 204), Vector2(574, 218), Vector2(526, 233)],
				[Vector2(480, 158), Vector2(487, 148), Vector2(545, 131), Vector2(552, 142), Vector2(547, 165), Vector2(486, 179)], [Vector2(480, 88), Vector2(486, 77), Vector2(535, 63), Vector2(542, 74), Vector2(536, 94), Vector2(486, 107)],
				[Vector2(429, 12), Vector2(436, 5), Vector2(480, -2), Vector2(487, 8), Vector2(482, 21), Vector2(435, 31)]], "way": 1.0, "land": Vector2(600, 610)},
		# here Jake throws us off (house_lift.gd); nobody goes in here
		{"id": "jake", "to": "store", "at": "ladder", "kind": "fly", "hidden": true, "zone": "floor", "foot": Vector2(440, 566), "under": "edge", "out": [392, 600, 430], "click": [], "glow": [], "way": 0.0, "land": Vector2(640, 630)},
		# he carries us on
		{"id": "lift", "to": "living", "at": "jake", "kind": "up", "hidden": true, "zone": "floor", "foot": Vector2(560, 535), "out": [470, -80, 430], "click": [], "glow": [], "way": 0.0, "land": Vector2(600, 610)}],
	"fridge": true,
	"fronts": [
		{"id": "edge", "base": -FAR, "poly": [Vector2(362, 499), Vector2(400, 488), Vector2(441, 477), Vector2(455, 476), Vector2(462, 486), Vector2(470, 520), Vector2(480, 640), Vector2(330, 640), Vector2(350, 550)]},
		{"id": "sofa_leg", "base": 446.0, "poly": [Vector2(601, 402), Vector2(606, 410), Vector2(618, 424), Vector2(672, 416), Vector2(679, 412), Vector2(679, 424), Vector2(676, 428), Vector2(673, 430), Vector2(673, 458), Vector2(666, 458), Vector2(664, 432),
			Vector2(624, 436), Vector2(621, 474), Vector2(613, 474), Vector2(612, 435), Vector2(603, 421)]},
		{"id": "trunk_a", "solid": true, "base": [1000.0, 402.0, 1060.0, 446.0], "poly": [Vector2(1000, 404), Vector2(1002, 350), Vector2(1004, 305), Vector2(1011, 240), Vector2(1030, 160), Vector2(1050, 100), Vector2(1084, 0), Vector2(1142, 0), Vector2(1125, 60),
			Vector2(1098, 110), Vector2(1072, 170), Vector2(1053, 212), Vector2(1049, 300), Vector2(1047, 390), Vector2(1052, 415), Vector2(1061, 438), Vector2(1056, 445), Vector2(1036, 444), Vector2(1015, 428)]},
		{"id": "table", "base": 452.0, "poly": [Vector2(684, 375), Vector2(690, 355), Vector2(712, 335), Vector2(745, 318), Vector2(790, 309), Vector2(835, 309), Vector2(875, 318), Vector2(900, 335), Vector2(911, 355), Vector2(908, 375),
			Vector2(895, 393), Vector2(876, 404), Vector2(875, 450), Vector2(865, 451), Vector2(866, 432), Vector2(766, 456), Vector2(765, 481), Vector2(755, 480), Vector2(752, 445), Vector2(748, 420), Vector2(712, 408), Vector2(716, 429),
			Vector2(709, 430), Vector2(703, 403), Vector2(691, 390)]},
		{"id": "trunk_b", "solid": true, "base": 490.0, "poly": [Vector2(1095, 488), Vector2(1097, 465), Vector2(1110, 430), Vector2(1135, 330), Vector2(1148, 250), Vector2(1150, 120), Vector2(1165, 0), Vector2(1200, 0), Vector2(1183, 90), Vector2(1187, 230),
			Vector2(1170, 330), Vector2(1130, 440), Vector2(1110, 494)]},
		{"id": "fridge", "base": [190.0, 625.0, 365.0, 545.0], "poly": [Vector2(366, 545), Vector2(362, 490), Vector2(356, 452), Vector2(345, 425), Vector2(325, 408), Vector2(298, 403), Vector2(240, 425), Vector2(160, 470), Vector2(116, 497),
			Vector2(106, 530), Vector2(107, 592), Vector2(130, 612), Vector2(190, 625), Vector2(240, 607), Vector2(310, 577)]},
		{"id": "face", "base": [190.0, 625.5, 365.0, 545.5], "poly": []},
		{"id": "trunk_c", "solid": true, "base": [1077.0, 552.0, 1162.0, 645.0], "poly": [Vector2(1078, 555), Vector2(1108, 505), Vector2(1150, 400), Vector2(1190, 300), Vector2(1240, 145), Vector2(1310, 0), Vector2(1331, 0), Vector2(1331, 628), Vector2(1262, 638),
			Vector2(1250, 647), Vector2(1160, 645), Vector2(1110, 602), Vector2(1085, 573)]}],
}

const LIVING := {
	"size": Vector2(1344, 756), "picture": "res://assets/house/living.jpg",
	# the floor is far from the camera, the boards of the trunk are near it: down here avatars are smaller ("small" of what
	# "k" says), and as big as before from the second line of "grows" on
	"horizon": 187.0, "k": 0.185, "small": 0.72, "grows": [762.0, 985.0], "start": Vector2(820, 660), "focus": Vector2(690, 420),
	"zones": {
		"floor": {
			"poly": [Vector2(256, 562), Vector2(288, 552), Vector2(292, 614), Vector2(378, 612), Vector2(440, 612), Vector2(520, 600), Vector2(570, 580), Vector2(585, 562), Vector2(622, 530), Vector2(655, 520), Vector2(710, 518), Vector2(745, 490),
				Vector2(770, 516), Vector2(815, 522), Vector2(868, 512), Vector2(880, 536), Vector2(970, 552), Vector2(1020, 528), Vector2(1036, 536), Vector2(1014, 610), Vector2(990, 690), Vector2(968, 748), Vector2(335, 748), Vector2(300, 680),
				Vector2(272, 610)],
			"holes": [[Vector2(584, 606), Vector2(588, 575), Vector2(620, 555), Vector2(700, 552), Vector2(742, 588), Vector2(738, 598), Vector2(705, 612), Vector2(640, 620)],
				[Vector2(302, 690), Vector2(310, 672), Vector2(385, 672), Vector2(395, 695), Vector2(372, 720), Vector2(325, 724)]]},
		"loft": {"lift": 245.0, "poly": [Vector2(226, 271), Vector2(262, 254), Vector2(332, 246), Vector2(322, 270), Vector2(300, 280), Vector2(240, 278)]}},
	"links": [
		{"a": "floor", "b": "loft", "foot": Vector2(276, 580), "rungs": [[250, 462, 556], [248, 413, 550], [260, 368, 544], [282, 338, 536], [304, 309, 528]], "land": Vector2(296, 272), "quick": 1.3},
		{"a": "loft", "b": "floor", "leap": true, "foot": Vector2(300, 274), "land": Vector2(452, 672)}],
	"seats": [
		{"id": "sofa1", "at": Vector2(472, 516), "look": 0.55, "edge": Vector2(8, 8), "lift": 62.0, "zone": "floor", "from": Vector2(500, 628), "on": "sofa", "round": 40.0},
		{"id": "sofa2", "at": Vector2(548, 494), "look": 0.55, "edge": Vector2(0, 11), "lift": 66.0, "zone": "floor", "from": Vector2(565, 606), "on": "sofa", "round": 40.0},
		{"id": "die", "at": Vector2(349, 650), "lift": 58.0, "zone": "floor", "from": Vector2(440, 716), "on": "die", "toy": "die",
			"click": [Vector2(300, 690), Vector2(312, 645), Vector2(350, 625), Vector2(385, 645), Vector2(396, 690), Vector2(372, 720), Vector2(325, 722)]},
		{"id": "table", "at": Vector2(655, 545), "look": 0.35, "edge": Vector2(0, 19), "lift": 50.0, "zone": "floor", "from": Vector2(700, 640), "on": "table",
			"click": [Vector2(588, 545), Vector2(605, 515), Vector2(700, 515), Vector2(722, 545), Vector2(738, 600), Vector2(640, 618), Vector2(588, 602)]},
		{"id": "stove", "at": Vector2(935, 432), "look": -0.5, "edge": Vector2(-12, 17), "lift": 94.0, "zone": "floor", "from": Vector2(930, 590), "burns": Rect2(812, 566, 180, 92), "click": [Vector2(874, 430), Vector2(930, 400), Vector2(1020, 430), Vector2(1015, 515), Vector2(975, 535), Vector2(880, 512)]},
		# the boards of the trunk: a click on the trunk leads to a free one of them (house.gd _on_trunk), there two arrows
		# ask up or down; "step" is its number from below
		{"id": "step1", "step": 1, "at": Vector2(1141, 536), "look": -0.45, "edge": Vector2(0, 3), "lift": 464.0, "zone": "floor", "from": Vector2(930, 690), "on": "wall_r", "rungs": [[1095, 672, 985]]},
		{"id": "step2", "step": 2, "at": Vector2(1249, 400), "look": -0.45, "edge": Vector2(0, 3), "lift": 615.0, "zone": "floor", "from": Vector2(930, 690), "on": "wall_r", "rungs": [[1095, 672, 985], [1141, 536, 1000]]},
		{"id": "step0", "step": 0, "at": Vector2(1095, 672), "look": -0.45, "edge": Vector2(0, 3), "lift": 313.0, "zone": "floor", "from": Vector2(930, 690), "on": "wall_r"},
		{"id": "step3", "step": 3, "at": Vector2(1264, 244), "look": -0.45, "edge": Vector2(0, 3), "lift": 786.0, "zone": "floor", "from": Vector2(930, 690), "on": "wall_r", "rungs": [[1095, 672, 985], [1141, 536, 1000], [1249, 400, 1015]]}],
	"exits": [
		{"id": "up", "to": "bedroom", "at": "boards", "kind": "up", "zone": "floor", "foot": Vector2(930, 690), "under": "top", "quick": 1.15,
			"rungs": [[1095, 672, 985], [1141, 536, 1000], [1249, 400, 1015], [1264, 244, 1030], [1190, 113, 1045]], "out": [1235, -190, 1060],
			"click": [[Vector2(1040, 630), Vector2(1075, 500), Vector2(1110, 380), Vector2(1110, 70), Vector2(1340, 70), Vector2(1340, 700), Vector2(1020, 700)]],
			"glow": [[Vector2(1040, 636), Vector2(1050, 634), Vector2(1161, 670), Vector2(1155, 717), Vector2(1028, 681)], [Vector2(1088, 503), Vector2(1204, 531), Vector2(1200, 574), Vector2(1079, 543)],
				[Vector2(1191, 373), Vector2(1314, 383), Vector2(1308, 433), Vector2(1185, 418)], [Vector2(1202, 229), Vector2(1325, 219), Vector2(1328, 262), Vector2(1207, 274)], [Vector2(1125, 103), Vector2(1249, 84), Vector2(1254, 127), Vector2(1131, 146)]],
			"way": 0.0, "trunk": true, "land": Vector2(830, 680)},
		# the trunk goes on down under the lowest board
		{"id": "boards", "to": "kitchen", "at": "trunk", "kind": "down", "zone": "floor", "foot": Vector2(930, 700), "under": "top", "quick": 1.15, "rungs": [[1095, 672, 985]], "out": [1130, 960, 985],
			"click": [[Vector2(1000, 700), Vector2(1344, 700), Vector2(1344, 756), Vector2(973, 756)]], "way": -1.0, "trunk": true, "land": Vector2(780, 690)},
		{"id": "jake", "to": "kitchen", "at": "trunk", "kind": "fly", "hidden": true, "zone": "floor", "foot": Vector2(930, 700), "under": "top", "out": [1130, 960, 985], "click": [], "glow": [], "way": 0.0, "land": Vector2(690, 690)},
		{"id": "lift", "to": "bedroom", "at": "jake", "kind": "up", "hidden": true, "zone": "floor", "foot": Vector2(930, 690), "under": "top", "out": [1235, -190, 1060], "click": [], "glow": [], "way": 0.0, "land": Vector2(830, 680)}],
	"fronts": [
		{"id": "sofa", "base": [432.0, 600.0, 612.0, 530.0], "poly": []},
		{"id": "table", "base": 604.0, "poly": [Vector2(590, 546), Vector2(597, 531), Vector2(625, 522), Vector2(627, 503), Vector2(641, 502), Vector2(640, 520), Vector2(670, 519), Vector2(703, 525), Vector2(719, 538), Vector2(720, 552),
			Vector2(732, 588), Vector2(738, 594), Vector2(723, 596), Vector2(724, 589), Vector2(712, 558), Vector2(695, 564), Vector2(703, 600), Vector2(709, 606), Vector2(690, 609), Vector2(694, 600), Vector2(686, 567), Vector2(645, 570),
			Vector2(641, 610), Vector2(647, 616), Vector2(629, 617), Vector2(633, 610), Vector2(636, 570), Vector2(602, 564), Vector2(597, 600), Vector2(604, 606), Vector2(584, 607), Vector2(588, 600), Vector2(594, 560)]},
		{"id": "trunk", "solid": true, "base": 604.0, "poly": [Vector2(295, 590), Vector2(293, 545), Vector2(297, 500), Vector2(300, 450), Vector2(306, 420), Vector2(322, 375), Vector2(350, 327), Vector2(383, 285), Vector2(397, 250), Vector2(412, 185),
			Vector2(424, 130), Vector2(425, 70), Vector2(405, 0), Vector2(438, 0), Vector2(453, 90), Vector2(495, 0), Vector2(528, 0), Vector2(490, 80), Vector2(478, 130), Vector2(462, 200), Vector2(452, 245), Vector2(425, 300), Vector2(388, 350),
			Vector2(367, 400), Vector2(358, 450), Vector2(358, 500), Vector2(366, 550), Vector2(378, 595), Vector2(353, 602), Vector2(345, 611), Vector2(318, 611), Vector2(297, 603)]},
		{"id": "die", "base": 706.0, "poly": [Vector2(304, 683), Vector2(312, 662), Vector2(326, 641), Vector2(350, 632), Vector2(362, 633), Vector2(376, 648), Vector2(390, 684), Vector2(385, 697), Vector2(370, 714), Vector2(326, 721), Vector2(312, 708)]},
		{"id": "wall_l", "solid": true, "base": FAR, "poly": [Vector2(0, 0), Vector2(258, 0), Vector2(235, 60), Vector2(212, 150), Vector2(203, 230), Vector2(208, 300), Vector2(224, 400), Vector2(243, 500), Vector2(252, 552), Vector2(263, 602), Vector2(277, 650),
			Vector2(297, 700), Vector2(325, 756), Vector2(0, 756)]},
		{"id": "wall_r", "solid": true, "base": FAR, "poly": [Vector2(1096, 0), Vector2(1106, 100), Vector2(1106, 250), Vector2(1091, 380), Vector2(1055, 500), Vector2(1048, 527), Vector2(1027, 600), Vector2(1012, 650), Vector2(995, 700), Vector2(973, 756),
			Vector2(1344, 756), Vector2(1344, 0)]}],
}

const BEDROOM := {
	"size": Vector2(2576, 1455), "picture": "res://assets/house/bedroom.jpg",
	"horizon": 12.0, "k": 0.128, "start": Vector2(1050, 1070), "focus": Vector2(1400, 760),
	"zones": {
		"floor": {"poly": [Vector2(470, 985), Vector2(520, 948), Vector2(640, 940), Vector2(870, 972), Vector2(1290, 985), Vector2(1380, 958), Vector2(1450, 930), Vector2(1420, 962), Vector2(1370, 1005), Vector2(1290, 1078), Vector2(1225, 1160),
			Vector2(1200, 1214), Vector2(860, 1158), Vector2(530, 1096)]},
		# the root of the tree, a step higher than the floor
		"root": {"lift": 55.0, "poly": [Vector2(1350, 592), Vector2(1500, 606), Vector2(1640, 600), Vector2(1725, 665), Vector2(1748, 760), Vector2(1740, 870), Vector2(1695, 970), Vector2(1620, 1030), Vector2(1540, 1000), Vector2(1500, 945), Vector2(1560, 860),
			Vector2(1580, 740), Vector2(1540, 680), Vector2(1430, 628)]},
		"bed": {"lift": 185.0, "on": "bed", "poly": [Vector2(790, 650), Vector2(880, 610), Vector2(1230, 640), Vector2(1420, 690), Vector2(1440, 740), Vector2(1280, 750), Vector2(1000, 740), Vector2(810, 730)]}},
	"links": [
		# only before the bed, beside the boards; from behind the bed one goes over it
		{"a": "floor", "b": "root", "jump": true, "gate": [Rect2(1280, 920, 180, 170), Rect2(1490, 850, 90, 170)], "via": "bed", "past": Rect2(1300, 560, 330, 190), "side": 1330.0},
		{"a": "root", "b": "floor", "jump": true, "gate": [Rect2(1490, 850, 90, 170), Rect2(1280, 920, 180, 170)], "via": "bed", "past": Rect2(1300, 560, 330, 190), "side": 1330.0},
		{"a": "floor", "b": "bed", "jump": true}, {"a": "root", "b": "bed", "jump": true}],
	"seats": [{"id": "drawer", "at": Vector2(1862, 462), "look": 0.6, "edge": Vector2(24, 18), "lift": 230.0, "zone": "root", "from": Vector2(1700, 690), "on": "drawer", "rungs": [[1738, 605, 700], [1748, 548, 698]],
		"click": [Vector2(1715, 400), Vector2(1890, 345), Vector2(2025, 435), Vector2(2020, 500), Vector2(1845, 550), Vector2(1770, 660), Vector2(1700, 640)]}],
	"exits": [
		{"id": "boards", "to": "living", "at": "up", "kind": "down", "zone": "floor", "foot": Vector2(1255, 1080), "also": {"root": Vector2(1560, 1000)}, "under": "top", "quick": 1.3,
			"rungs": [[1440, 1062, 1120], [1360, 1138, 1200], [1262, 1246, 1310], [1198, 1378, 1440]], "out": [1150, 1640, 1560],
			"click": [[Vector2(1370, 1010), Vector2(1420, 980), Vector2(1520, 1095), Vector2(1430, 1200), Vector2(1330, 1300), Vector2(1280, 1450), Vector2(1100, 1450), Vector2(1150, 1300), Vector2(1200, 1170)]],
			"glow": [[Vector2(1375, 1010), Vector2(1388, 992), Vector2(1412, 987), Vector2(1506, 1080), Vector2(1508, 1097), Vector2(1478, 1117), Vector2(1462, 1113)], [Vector2(1293, 1080), Vector2(1330, 1059), Vector2(1424, 1160), Vector2(1420, 1174), Vector2(1390, 1190), Vector2(1376, 1185)],
				[Vector2(1201, 1206), Vector2(1222, 1166), Vector2(1236, 1165), Vector2(1310, 1245), Vector2(1314, 1258), Vector2(1294, 1300), Vector2(1280, 1300)], [Vector2(1136, 1345), Vector2(1152, 1307), Vector2(1168, 1307), Vector2(1256, 1390), Vector2(1247, 1430), Vector2(1235, 1432)]],
			"way": -1.0, "land": Vector2(1040, 1070)},
		{"id": "bmo", "to": "menu", "at": "", "kind": "bmo", "zone": "root", "foot": Vector2(1640, 900), "under": "top", "out": [1904, 881, 955], "click": [], "glow": [], "way": 0.0, "land": Vector2(1150, 1080), "land_zone": "floor"},
		{"id": "jake", "to": "living", "at": "up", "kind": "fly", "hidden": true, "zone": "floor", "foot": Vector2(1255, 1080), "under": "top", "out": [1150, 1640, 1560], "click": [], "glow": [], "way": 0.0, "land": Vector2(880, 1050)}],
	"bmo": {"at": Vector2(1832, 780), "scale": 0.25, "base": 1005.0},
	"fronts": [
		{"id": "drawer", "base": 780.0, "poly": [Vector2(1720, 410), Vector2(1737, 412), Vector2(1843, 492), Vector2(1880, 480), Vector2(1950, 460), Vector2(2020, 440), Vector2(2022, 500), Vector2(1920, 530), Vector2(1845, 549), Vector2(1790, 515), Vector2(1724, 470)]},
		{"id": "bed", "base": [1300.0, 960.0, 1555.0, 850.0], "poly": [Vector2(1235, 640), Vector2(1270, 625), Vector2(1300, 612), Vector2(1324, 582), Vector2(1333, 584), Vector2(1330, 605), Vector2(1318, 630), Vector2(1345, 636), Vector2(1400, 648), Vector2(1462, 655), Vector2(1483, 672), Vector2(1486, 690),
			Vector2(1507, 702), Vector2(1521, 728), Vector2(1555, 708), Vector2(1559, 722), Vector2(1553, 790), Vector2(1540, 846), Vector2(1498, 846), Vector2(1330, 945), Vector2(1318, 958), Vector2(1282, 954), Vector2(1240, 880)]},
		{"id": "wall_l", "solid": true, "base": FAR, "poly": [Vector2(0, 0), Vector2(392, 0), Vector2(385, 300), Vector2(358, 600), Vector2(362, 700), Vector2(385, 800), Vector2(412, 900), Vector2(440, 955), Vector2(467, 1005), Vector2(495, 1055), Vector2(525, 1100), Vector2(557, 1150),
			Vector2(585, 1200), Vector2(628, 1300), Vector2(660, 1400), Vector2(682, 1455), Vector2(0, 1455)]},
		{"id": "wall_r", "solid": true, "base": FAR, "poly": [Vector2(2142, 0), Vector2(2160, 200), Vector2(2178, 400), Vector2(2170, 550), Vector2(2150, 690), Vector2(2125, 760), Vector2(2105, 805), Vector2(2085, 852), Vector2(2064, 902), Vector2(2042, 950), Vector2(2020, 1000), Vector2(1970, 1100),
			Vector2(1925, 1200), Vector2(1885, 1300), Vector2(1850, 1400), Vector2(1835, 1455), Vector2(2576, 1455), Vector2(2576, 0)]}],
}

const ALL := {"street": STREET, "store": STORE, "kitchen": KITCHEN, "living": LIVING, "bedroom": BEDROOM}
const ORDER := ["street", "store", "kitchen", "living", "bedroom"]


static func exit_of(place: String, id: String) -> Dictionary:
	for e: Dictionary in ALL[place]["exits"]:
		if e["id"] == id:
			return e
	return {}


static func seat_of(place: String, id: String) -> Dictionary:
	for s: Dictionary in ALL[place]["seats"]:
		if s["id"] == id:
			return s
	return {}


## The size of an avatar on the floor at this line of the picture.
static func diameter(place: String, floor_y: float) -> float:
	var p: Dictionary = ALL[place]
	var d: float = p["k"] * (floor_y - p["horizon"])
	if p.has("small"):
		d *= lerpf(p["small"], 1.0, smoothstep(p["grows"][0], p["grows"][1], floor_y))
	return maxf(12.0, d)


static func lift(place: String, zone: String) -> float:
	return ALL[place]["zones"][zone].get("lift", 0.0)


static func inside(poly: Array, p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, PackedVector2Array(poly))


## The masks of the outline that glows round an exit: "<place>/<exit>" or "<place>/<exit>_0", 1...
static func glow_masks(place: String, id: String) -> Array:
	if Masks.RECTS.has(place + "/" + id):
		return [place + "/" + id]
	var all := []
	while Masks.RECTS.has("%s/%s_%d" % [place, id, all.size()]):
		all.append("%s/%s_%d" % [place, id, all.size()])
	return all


## The front parts from the far one to the near one: [{"id", "base", "poly"}, ...] with the door's leaf and BMO.
static func fronts(place: String) -> Array:
	var p: Dictionary = ALL[place]
	var all: Array = p["fronts"].duplicate()
	if p.has("door"):
		all.append({"id": "door", "base": p["door"]["base"]})
	if p.has("jake"):
		all.append({"id": "jake", "base": 690.0})
	if p.has("bmo"):
		all.append({"id": "bmo", "base": p["bmo"]["base"]})
	all.sort_custom(func(a, b): return _mean(a["base"]) < _mean(b["base"]))
	return all


static func _mean(base: Variant) -> float:
	return (base[1] + base[3]) * 0.5 if base is Array else float(base)


## The line a front part stands on, at this x.
static func base_at(base: Variant, x: float) -> float:
	if base is Array:
		return lerpf(base[1], base[3], clampf((x - base[0]) / (base[2] - base[0]), 0.0, 1.0))
	return float(base)
