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
##             "rim": it stands on a narrow edge that goes up so much to the right: each foot on it
##             "look": where the seat faces, radians: 0 to us, more to the right
##             "burns": at night it is too hot for long: they jump off and run in circles on this oval before it
##   exits     to the other places: "rungs" [x, y, floor line], "out" where it leaves the picture
##   fronts    what covers an avatar that is behind it, cut out of the picture by "poly"; "base" the line it
##             stands on (a number, or [x0, y0, x1, y1] for a thing that stands aslant)
##             "also": the foot of it for those who are in another zone that touches it
##   "under": the avatar on this way is under that front part; "top": over everything

const Flight = preload("res://scripts/ui/house/house_flight.gd")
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
	"exits": [{"id": "door", "to": "store", "at": "door", "kind": "fade", "zone": "floor", "foot": Vector2(863, 880), "out": [857, 857, 857], "door": true, "thin": 27.0,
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
	"door": {"quad": [Vector2(828, 812), Vector2(864, 812), Vector2(874, 858), Vector2(841, 859)], "hinge": "left", "gap": Color(0.09, 0.04, 0.03), "beyond": ["store", Vector2(905, 372), 5.6], "base": 866.0, "wide": 0.8},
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
		{"id": "door", "to": "street", "at": "door", "kind": "fade", "zone": "floor", "foot": Vector2(113, 776), "out": [96, 704, 704], "door": true, "thin": 84.0, "under": "door",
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
	"door": {"quad": [Vector2(70, 361), Vector2(216, 376), Vector2(198, 668), Vector2(43, 726)], "hinge": "right", "gap": Color(0.72, 0.93, 0.62), "beyond": ["street", Vector2(1306, 482), 1.45], "base": 740.0, "wide": 0.74},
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
		"table": {"lift": 78.0, "on": "table", "poly": [Vector2(715, 372), Vector2(735, 345), Vector2(800, 326), Vector2(840, 330), Vector2(838, 340), Vector2(816, 349),
			Vector2(815, 394), Vector2(790, 402), Vector2(735, 394)]}},      # not where the pancakes are (house_pancakes.gd)
	"links": [{"a": "floor", "b": "table", "jump": true}],
	"seats": [
		{"id": "sofa1", "at": Vector2(648, 390), "look": 0.9, "edge": Vector2(0, 20), "lift": 62.0, "zone": "floor", "from": Vector2(670, 505), "round": 34.0},
		{"id": "sofa2", "at": Vector2(660, 338), "look": 0.8, "edge": Vector2(22, 8), "lift": 66.0, "zone": "table", "from": Vector2(735, 370), "round": 27.0},
		{"id": "sofa3", "at": Vector2(702, 306), "look": 0.55, "edge": Vector2(4, 16), "lift": 66.0, "zone": "table", "from": Vector2(745, 350), "round": 27.0},
		{"id": "sofa4", "at": Vector2(754, 290), "look": 0.35, "edge": Vector2(0, 10), "lift": 66.0, "zone": "table", "from": Vector2(775, 338), "round": 27.0},
		{"id": "sofa5", "at": Vector2(808, 287), "look": -0.2, "edge": Vector2(0, 9), "lift": 66.0, "zone": "table", "from": Vector2(805, 335), "round": 27.0},
		{"id": "sofa6", "at": Vector2(863, 292), "look": -0.4, "edge": Vector2(0, 8), "lift": 66.0, "zone": "table", "from": Vector2(836, 338), "round": 27.0},
		{"id": "sofa7", "at": Vector2(918, 322), "look": -0.4, "edge": Vector2(20, 29), "lift": 62.0, "zone": "floor", "from": Vector2(945, 428), "round": 32.0},
		# on its front edge, the lid stands open behind: from there one throws ice; "cold": in it, the lid is shut
		{"id": "cold", "at": Vector2(235, 590), "lift": 15.0, "zone": "floor", "from": Vector2(330, 625), "hidden": true, "click": []},
		{"id": "fridge", "at": Vector2(301, 485), "look": 0.45, "edge": Vector2(-4, 14), "rim": -0.52, "lift": 90.0, "zone": "floor", "from": Vector2(330, 625), "on": "face",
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
		# past the yellow boots, round behind the trunk: over the bridge into the left tower
		{"id": "tree", "to": "tree", "at": "back", "kind": "fade", "runs": true, "zone": "floor", "foot": Vector2(1083, 428), "out": [1170, 382, 382],
			"click": [[Vector2(1050, 270), Vector2(1055, 215), Vector2(1071, 173), Vector2(1149, 210), Vector2(1150, 243), Vector2(1140, 287), Vector2(1123, 357), Vector2(1101, 446), Vector2(1060, 441), Vector2(1047, 391)], [Vector2(1020, 120), Vector2(1196, 178), Vector2(1196, 232), Vector2(1020, 158)]],
			"glow": [[Vector2(1050, 270), Vector2(1055, 215), Vector2(1071, 173), Vector2(1149, 210), Vector2(1150, 243), Vector2(1140, 287), Vector2(1123, 357), Vector2(1101, 446), Vector2(1060, 441), Vector2(1047, 391)]], "way": 0.0, "land": Vector2(985, 540)},
		# here Jake throws us off (house_lift.gd); nobody goes in here
		{"id": "jake", "to": "store", "at": "ladder", "kind": "fly", "hidden": true, "zone": "floor", "foot": Vector2(440, 566), "under": "edge", "out": [392, 600, 430], "click": [], "glow": [], "way": 0.0, "land": Vector2(640, 630)},
		# he carries us on
		{"id": "lift", "to": "living", "at": "jake", "kind": "up", "hidden": true, "zone": "floor", "foot": Vector2(560, 535), "out": [470, -80, 430], "click": [], "glow": [], "way": 0.0, "land": Vector2(600, 610)}],
	"fridge": true,
	"fronts": [
		{"id": "edge", "base": -FAR, "poly": [Vector2(362, 499), Vector2(400, 488), Vector2(441, 477), Vector2(455, 476), Vector2(462, 486), Vector2(470, 520), Vector2(480, 640), Vector2(330, 640), Vector2(350, 550)]},
		{"id": "sofa_leg", "base": 446.0, "poly": [Vector2(601, 402), Vector2(606, 410), Vector2(618, 424), Vector2(672, 416), Vector2(679, 412), Vector2(679, 424), Vector2(676, 428), Vector2(673, 430), Vector2(673, 458), Vector2(666, 458), Vector2(664, 432),
			Vector2(624, 436), Vector2(621, 474), Vector2(613, 474), Vector2(612, 435), Vector2(603, 421)]},
		{"id": "trunk_a", "past": 1050.0, "solid": true, "base": [1000.0, 402.0, 1060.0, 446.0], "poly": [Vector2(1000, 404), Vector2(1002, 350), Vector2(1004, 305), Vector2(1011, 240), Vector2(1030, 160), Vector2(1050, 100), Vector2(1084, 0), Vector2(1142, 0), Vector2(1125, 60),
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
		{"a": "floor", "b": "loft", "foot": Vector2(262, 580), "round": Vector2(262, 612), "rungs": [[250, 462, 556], [248, 413, 550], [260, 368, 544], [282, 338, 536], [304, 309, 528]], "land": Vector2(296, 272), "quick": 1.3},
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
		{"id": "step3", "step": 3, "at": Vector2(1264, 244), "look": -0.45, "edge": Vector2(0, 3), "lift": 786.0, "zone": "floor", "from": Vector2(930, 690), "on": "wall_r", "rungs": [[1095, 672, 985], [1141, 536, 1000], [1249, 400, 1015]]},
		{"id": "step4", "step": 4, "at": Vector2(1190, 113), "look": -0.45, "edge": Vector2(0, 3), "lift": 932.0, "zone": "floor", "from": Vector2(930, 690), "on": "wall_r", "rungs": [[1095, 672, 985], [1141, 536, 1000], [1249, 400, 1015], [1264, 244, 1030]]}],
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
		"root": {"lift": 55.0, "poly": [Vector2(1350, 592), Vector2(1500, 606), Vector2(1640, 600), Vector2(1725, 665), Vector2(1748, 760), Vector2(1740, 870), Vector2(1695, 970), Vector2(1620, 1030), Vector2(1540, 1000), Vector2(1500, 945), Vector2(1585, 870),
			Vector2(1612, 745), Vector2(1560, 690), Vector2(1430, 628)]},
		# on Finn's bed and on the sheets of Jake's one stands; by the buttons «lie» and «sit» of the square on oneself one lies
		# down there ("lie": the zone of those who lie, "lie_at": where) or sits on its edge ("sit"). "hidden": no click leads there
		"mat": {"lift": 185.0, "lie": "bed", "on": "bed", "poly": [Vector2(790, 650), Vector2(880, 610), Vector2(1230, 640), Vector2(1420, 690), Vector2(1440, 740), Vector2(1280, 750), Vector2(1000, 740), Vector2(810, 730)]},
		"bed": {"lift": 185.0, "hidden": true, "on": "bed", "poly": [Vector2(790, 650), Vector2(880, 610), Vector2(1230, 640), Vector2(1420, 690), Vector2(1440, 740), Vector2(1280, 750), Vector2(1000, 740), Vector2(810, 730)]},
		"sheet": {"lift": 230.0, "lie": "bed2", "lie_at": Vector2(1880, 432), "sit": "drawer", "hidden": true, "on": "drawer", "poly": [Vector2(1800, 430), Vector2(1890, 385), Vector2(1970, 425), Vector2(1862, 468)]},
		"bed2": {"lift": 230.0, "hidden": true, "on": "drawer", "poly": [Vector2(1800, 430), Vector2(1890, 385), Vector2(1970, 425), Vector2(1862, 468)]}},
	"links": [
		# only before the bed, beside the boards; from behind the bed one goes over it
		{"a": "floor", "b": "root", "jump": true, "gate": [Rect2(1280, 920, 180, 170), Rect2(1490, 850, 90, 170)], "via": "mat", "past": Rect2(1300, 560, 330, 190), "side": 1330.0},
		{"a": "root", "b": "floor", "jump": true, "gate": [Rect2(1490, 850, 90, 170), Rect2(1280, 920, 180, 170)], "via": "mat", "past": Rect2(1300, 560, 330, 190), "side": 1330.0},
		{"a": "floor", "b": "mat", "jump": true}, {"a": "root", "b": "mat", "jump": true}, {"a": "mat", "b": "bed", "flat": true}, {"a": "sheet", "b": "bed2", "flat": true},
		{"a": "root", "b": "sheet", "foot": Vector2(1700, 690), "rungs": [[1738, 605, 700], [1748, 548, 698]], "land": Vector2(1840, 448), "z": "over:drawer", "quick": 1.2},
		{"a": "sheet", "b": "root", "foot": Vector2(1815, 440), "rungs": [[1748, 548, 698], [1738, 605, 700]], "land": Vector2(1700, 690), "z": "over:drawer", "quick": 1.2}],
	"seats": [{"id": "drawer", "at": Vector2(1862, 462), "look": 0.6, "edge": Vector2(24, 18), "lift": 230.0, "zone": "root", "from": Vector2(1700, 690), "on": "drawer", "stand": "sheet", "rungs": [[1738, 605, 700], [1748, 548, 698]],
		"click": [Vector2(1715, 400), Vector2(1890, 345), Vector2(2025, 435), Vector2(2020, 500), Vector2(1845, 550), Vector2(1770, 660), Vector2(1700, 640)]},
		# Finn's desk: up by the handles of its three drawers; where the arrow lies, and the corner that looks at Jake's bed (the
		# drawer with the sheets). "top": from there one can run over it and leap right into that bed (house_walk.gd _over_desk)
		{"id": "desk1", "at": Vector2(1408, 322), "look": 0.12, "edge": Vector2(0, 6), "lift": 328.0, "zone": "root", "from": Vector2(1480, 612), "top": true, "else": "desk2", "rungs": [[1466, 542, 655], [1470, 485, 655], [1459, 421, 655]],
			"click": [Vector2(1182, 258), Vector2(1335, 225), Vector2(1500, 262), Vector2(1500, 350), Vector2(1580, 372), Vector2(1536, 590), Vector2(1370, 555), Vector2(1395, 325)]},
		{"id": "desk2", "at": Vector2(1636, 326), "look": 0.95, "edge": Vector2(10, 2), "lift": 324.0, "zone": "root", "from": Vector2(1480, 612), "top": true, "else": "desk1", "rungs": [[1466, 542, 655], [1470, 485, 655], [1459, 421, 655], [1500, 338, 652]],
			"click": [Vector2(1505, 262), Vector2(1665, 310), Vector2(1650, 345), Vector2(1580, 370), Vector2(1505, 350)]}],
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

## The New Year room (house_tree.gd) in the left tower: the picture of the mode «Новогодняя ёлка» (ny_room.gd) with its floor.
## "bed" is the rug: who goes there by the button «lie» lies down on it, just as on Finn's bed.
const TREE := {
	"size": Vector2(2688, 1512), "picture": "res://assets/bg/new_year_room.jpg",
	"horizon": -30.0, "k": 0.1154, "start": Vector2(1500, 1330), "focus": Vector2(1400, 900), "tree": true,
	"zones": {
		"floor": {
			"poly": [Vector2(20, 920), Vector2(235, 925), Vector2(420, 880), Vector2(540, 905), Vector2(590, 965), Vector2(680, 975), Vector2(830, 945), Vector2(840, 912), Vector2(920, 900), Vector2(1000, 895), Vector2(1180, 888), Vector2(1480, 880), Vector2(1640, 888), Vector2(1720, 880), Vector2(1810, 890), Vector2(1900, 898), Vector2(2160, 896), Vector2(2350, 896), Vector2(2440, 955), Vector2(2560, 975), Vector2(2670, 985), Vector2(2670, 1500), Vector2(14, 1500)],
			"holes": [[Vector2(275, 1100), Vector2(258, 1122), Vector2(213, 1136), Vector2(157, 1136), Vector2(112, 1122), Vector2(95, 1100), Vector2(112, 1078), Vector2(157, 1064), Vector2(213, 1064), Vector2(258, 1078)],
				[Vector2(348, 1180), Vector2(330, 1204), Vector2(282, 1218), Vector2(224, 1218), Vector2(176, 1204), Vector2(158, 1180), Vector2(176, 1156), Vector2(224, 1142), Vector2(282, 1142), Vector2(330, 1156)],
				[Vector2(240, 1325), Vector2(223, 1347), Vector2(178, 1361), Vector2(122, 1361), Vector2(77, 1347), Vector2(60, 1325), Vector2(77, 1303), Vector2(122, 1289), Vector2(178, 1289), Vector2(223, 1303)],
				[Vector2(380, 1385), Vector2(362, 1407), Vector2(314, 1421), Vector2(256, 1421), Vector2(208, 1407), Vector2(190, 1385), Vector2(208, 1363), Vector2(256, 1349), Vector2(314, 1349), Vector2(362, 1363)],
				[Vector2(599, 1470), Vector2(578, 1495), Vector2(522, 1510), Vector2(452, 1510), Vector2(396, 1495), Vector2(375, 1470), Vector2(396, 1445), Vector2(452, 1430), Vector2(522, 1430), Vector2(578, 1445)],
				[Vector2(566, 1083), Vector2(556, 1095), Vector2(531, 1102), Vector2(501, 1102), Vector2(476, 1095), Vector2(466, 1083), Vector2(476, 1071), Vector2(501, 1064), Vector2(531, 1064), Vector2(556, 1071)],
				[Vector2(555, 1265), Vector2(539, 1291), Vector2(496, 1308), Vector2(444, 1308), Vector2(401, 1291), Vector2(385, 1265), Vector2(401, 1239), Vector2(444, 1222), Vector2(496, 1222), Vector2(539, 1239)],
				[Vector2(570, 1270), Vector2(650, 1240), Vector2(850, 1290), Vector2(845, 1330), Vector2(765, 1365), Vector2(580, 1305)],
				[Vector2(980, 1420), Vector2(962, 1448), Vector2(914, 1466), Vector2(856, 1466), Vector2(808, 1448), Vector2(790, 1420), Vector2(808, 1392), Vector2(856, 1374), Vector2(914, 1374), Vector2(962, 1392)],
				[Vector2(1160, 1405), Vector2(1141, 1426), Vector2(1092, 1438), Vector2(1032, 1438), Vector2(983, 1426), Vector2(964, 1405), Vector2(983, 1384), Vector2(1032, 1372), Vector2(1092, 1372), Vector2(1141, 1384)],
				[Vector2(1330, 1185), Vector2(1400, 1160), Vector2(1560, 1160), Vector2(1700, 1130), Vector2(1735, 1150), Vector2(1700, 1180), Vector2(1560, 1215), Vector2(1520, 1255), Vector2(1400, 1250), Vector2(1330, 1225)],
				[Vector2(1840, 1205), Vector2(1950, 1180), Vector2(2070, 1180), Vector2(2080, 1235), Vector2(1935, 1268), Vector2(1850, 1240)],
				[Vector2(2380, 975), Vector2(2360, 996), Vector2(2309, 1009), Vector2(2245, 1009), Vector2(2194, 996), Vector2(2174, 975), Vector2(2194, 954), Vector2(2245, 941), Vector2(2309, 941), Vector2(2360, 954)],
				[Vector2(2488, 1040), Vector2(2467, 1065), Vector2(2412, 1080), Vector2(2344, 1080), Vector2(2289, 1065), Vector2(2268, 1040), Vector2(2289, 1015), Vector2(2344, 1000), Vector2(2412, 1000), Vector2(2467, 1015)]]},
		"bed": {"rug": true, "poly": [Vector2(800, 960), Vector2(1000, 905), Vector2(1270, 890), Vector2(1480, 885), Vector2(1700, 925), Vector2(1810, 985), Vector2(2010, 1000), Vector2(2170, 1020), Vector2(2225, 1070), Vector2(2400, 1125), Vector2(2420, 1165), Vector2(2250, 1195), Vector2(2150, 1250), Vector2(2000, 1290), Vector2(1880, 1350), Vector2(1700, 1400), Vector2(1560, 1450), Vector2(1400, 1465), Vector2(1240, 1440), Vector2(1200, 1390), Vector2(1160, 1310), Vector2(980, 1230), Vector2(840, 1200), Vector2(640, 1120), Vector2(600, 1095), Vector2(640, 1040), Vector2(760, 985)],
			"holes": [[Vector2(1330, 1185), Vector2(1400, 1160), Vector2(1560, 1160), Vector2(1700, 1130), Vector2(1735, 1150), Vector2(1700, 1180), Vector2(1560, 1215), Vector2(1520, 1255), Vector2(1400, 1250), Vector2(1330, 1225)], [Vector2(1840, 1205), Vector2(1950, 1180), Vector2(2070, 1180), Vector2(2080, 1235), Vector2(1935, 1268), Vector2(1850, 1240)]]}},
	"links": [{"a": "floor", "b": "bed", "flat": true}],
	"seats": [
		{"id": "corner", "at": Vector2(193, 696), "look": 0.5, "lift": 71.0, "zone": "floor", "from": Vector2(231, 935), "click": [Vector2(301, 721), Vector2(287, 746), Vector2(249, 763), Vector2(196, 770), Vector2(144, 763), Vector2(105, 746), Vector2(91, 721), Vector2(105, 697), Vector2(143, 679), Vector2(196, 672), Vector2(249, 679), Vector2(287, 697)]},
		{"id": "stack1", "at": Vector2(319, 774), "look": 0.45, "lift": 73.0, "zone": "floor", "from": Vector2(330, 925), "click": [Vector2(420, 798), Vector2(407, 825), Vector2(371, 844), Vector2(322, 851), Vector2(273, 844), Vector2(237, 825), Vector2(224, 798), Vector2(237, 771), Vector2(273, 752), Vector2(322, 745), Vector2(371, 752), Vector2(407, 771)]},
		{"id": "stack2", "at": Vector2(483, 798), "look": 0.4, "lift": 56.0, "zone": "floor", "from": Vector2(478, 930), "click": [Vector2(542, 812), Vector2(534, 833), Vector2(512, 848), Vector2(483, 854), Vector2(454, 848), Vector2(432, 833), Vector2(424, 812), Vector2(432, 791), Vector2(454, 776), Vector2(483, 770), Vector2(512, 776), Vector2(534, 791)]},
		{"id": "patch", "at": Vector2(115, 829), "look": 0.5, "lift": 56.0, "zone": "floor", "from": Vector2(100, 945), "click": [Vector2(210, 843), Vector2(197, 868), Vector2(162, 886), Vector2(115, 893), Vector2(67, 886), Vector2(32, 868), Vector2(20, 843), Vector2(32, 818), Vector2(67, 799), Vector2(115, 792), Vector2(162, 799), Vector2(197, 818)]},
		{"id": "sofa1", "at": Vector2(297, 619), "look": 0.5, "lift": 98.0, "zone": "floor", "from": Vector2(330, 920), "click": [Vector2(337, 613), Vector2(333, 638), Vector2(319, 657), Vector2(301, 664), Vector2(283, 657), Vector2(269, 638), Vector2(265, 613), Vector2(269, 588), Vector2(283, 570), Vector2(301, 563), Vector2(319, 570), Vector2(333, 588)]},
		{"id": "sofa2", "at": Vector2(381, 652), "look": 0.35, "lift": 65.0, "zone": "floor", "from": Vector2(380, 915), "click": [Vector2(417, 623), Vector2(412, 655), Vector2(396, 678), Vector2(375, 686), Vector2(354, 678), Vector2(339, 655), Vector2(333, 623), Vector2(339, 592), Vector2(354, 568), Vector2(375, 560), Vector2(396, 568), Vector2(412, 592)]},
		{"id": "sofa3", "at": Vector2(469, 647), "look": 0.2, "lift": 70.0, "zone": "floor", "from": Vector2(430, 910), "click": [Vector2(511, 602), Vector2(505, 641), Vector2(489, 669), Vector2(466, 679), Vector2(444, 669), Vector2(427, 641), Vector2(421, 602), Vector2(427, 564), Vector2(444, 535), Vector2(466, 525), Vector2(489, 535), Vector2(505, 564)]},
		{"id": "sofa4", "at": Vector2(557, 641), "look": -0.1, "lift": 76.0, "zone": "floor", "from": Vector2(460, 915), "click": [Vector2(599, 609), Vector2(594, 643), Vector2(578, 667), Vector2(557, 676), Vector2(536, 667), Vector2(521, 643), Vector2(515, 609), Vector2(521, 575), Vector2(536, 551), Vector2(557, 542), Vector2(578, 551), Vector2(594, 575)]},
		{"id": "sofa5", "at": Vector2(637, 619), "look": -0.3, "lift": 98.0, "zone": "floor", "from": Vector2(500, 915), "click": [Vector2(683, 616), Vector2(678, 641), Vector2(664, 660), Vector2(644, 666), Vector2(624, 660), Vector2(610, 641), Vector2(605, 616), Vector2(610, 591), Vector2(624, 572), Vector2(644, 566), Vector2(664, 572), Vector2(678, 591)]},
		{"id": "armchair", "at": Vector2(696, 857), "look": 0.45, "lift": 112.0, "zone": "floor", "from": Vector2(740, 1010), "click": [Vector2(819, 812), Vector2(800, 879), Vector2(749, 927), Vector2(679, 945), Vector2(609, 927), Vector2(558, 879), Vector2(539, 812), Vector2(558, 746), Vector2(609, 697), Vector2(679, 679), Vector2(749, 697), Vector2(800, 746)]},
		{"id": "chest", "at": Vector2(857, 647), "look": 0.2, "lift": 87.0, "zone": "floor", "from": Vector2(870, 935), "click": [Vector2(930, 672), Vector2(920, 700), Vector2(893, 720), Vector2(857, 728), Vector2(820, 720), Vector2(794, 700), Vector2(784, 672), Vector2(794, 644), Vector2(820, 624), Vector2(857, 616), Vector2(893, 624), Vector2(920, 644)]},
		{"id": "gold_chair", "at": Vector2(1067, 823), "look": 0.4, "lift": 62.0, "zone": "floor", "from": Vector2(1090, 905), "click": [Vector2(1193, 756), Vector2(1176, 818), Vector2(1128, 863), Vector2(1064, 879), Vector2(1000, 863), Vector2(952, 818), Vector2(935, 756), Vector2(952, 694), Vector2(1000, 649), Vector2(1064, 633), Vector2(1128, 649), Vector2(1176, 694)]},
		{"id": "stool1", "at": Vector2(885, 829), "look": 0.3, "lift": 73.0, "zone": "floor", "from": Vector2(890, 925), "click": [Vector2(932, 847), Vector2(926, 871), Vector2(909, 888), Vector2(885, 895), Vector2(861, 888), Vector2(844, 871), Vector2(837, 847), Vector2(844, 823), Vector2(861, 806), Vector2(885, 799), Vector2(909, 806), Vector2(926, 823)]},
		{"id": "stool2", "at": Vector2(515, 930), "look": 0.4, "lift": 91.0, "zone": "floor", "from": Vector2(600, 1060), "click": [Vector2(568, 966), Vector2(561, 993), Vector2(542, 1012), Vector2(515, 1019), Vector2(489, 1012), Vector2(469, 993), Vector2(462, 966), Vector2(469, 939), Vector2(489, 920), Vector2(515, 913), Vector2(542, 920), Vector2(561, 939)]},
		{"id": "chair", "at": Vector2(483, 1085), "look": 0.6, "lift": 136.0, "zone": "floor", "from": Vector2(590, 1210), "click": [Vector2(557, 1092), Vector2(545, 1155), Vector2(511, 1201), Vector2(465, 1218), Vector2(419, 1201), Vector2(385, 1155), Vector2(372, 1092), Vector2(385, 1029), Vector2(419, 983), Vector2(465, 966), Vector2(511, 983), Vector2(545, 1029)]},
		{"id": "bench1", "at": Vector2(658, 1215), "look": 0.3, "lift": 110.0, "zone": "floor", "from": Vector2(690, 1395), "click": [Vector2(721, 1232), Vector2(712, 1261), Vector2(686, 1283), Vector2(651, 1291), Vector2(616, 1283), Vector2(590, 1261), Vector2(581, 1232), Vector2(590, 1203), Vector2(616, 1181), Vector2(651, 1173), Vector2(686, 1181), Vector2(712, 1203)]},
		{"id": "bench2", "at": Vector2(777, 1249), "look": 0.2, "lift": 98.0, "zone": "floor", "from": Vector2(740, 1410), "click": [Vector2(848, 1267), Vector2(840, 1296), Vector2(816, 1318), Vector2(784, 1326), Vector2(752, 1318), Vector2(728, 1296), Vector2(720, 1267), Vector2(728, 1238), Vector2(752, 1216), Vector2(784, 1208), Vector2(816, 1216), Vector2(840, 1238)]},
		{"id": "striped", "at": Vector2(1250, 815), "look": 0.3, "lift": 42.0, "zone": "floor", "from": Vector2(1245, 900), "click": [Vector2(1313, 819), Vector2(1304, 839), Vector2(1280, 853), Vector2(1246, 858), Vector2(1212, 853), Vector2(1188, 839), Vector2(1179, 819), Vector2(1188, 799), Vector2(1212, 785), Vector2(1246, 780), Vector2(1280, 785), Vector2(1304, 799)]},
		{"id": "red_far", "at": Vector2(1421, 778), "look": 0.1, "lift": 68.0, "zone": "floor", "from": Vector2(1420, 900), "click": [Vector2(1511, 798), Vector2(1499, 820), Vector2(1466, 837), Vector2(1421, 843), Vector2(1376, 837), Vector2(1343, 820), Vector2(1331, 798), Vector2(1343, 776), Vector2(1376, 759), Vector2(1421, 753), Vector2(1466, 759), Vector2(1499, 776)]},
		{"id": "blue_far", "at": Vector2(1558, 801), "look": -0.2, "lift": 73.0, "zone": "floor", "from": Vector2(1560, 905), "click": [Vector2(1631, 826), Vector2(1621, 850), Vector2(1595, 867), Vector2(1558, 874), Vector2(1522, 867), Vector2(1495, 850), Vector2(1485, 826), Vector2(1495, 802), Vector2(1522, 785), Vector2(1558, 778), Vector2(1595, 785), Vector2(1621, 802)]},
		{"id": "pouf1", "at": Vector2(183, 966), "look": 0.6, "lift": 87.0, "zone": "floor", "from": Vector2(330, 1060), "click": [Vector2(276, 997), Vector2(263, 1026), Vector2(230, 1048), Vector2(183, 1056), Vector2(137, 1048), Vector2(103, 1026), Vector2(91, 997), Vector2(103, 967), Vector2(137, 946), Vector2(183, 938), Vector2(230, 946), Vector2(263, 967)]},
		{"id": "quilt1", "at": Vector2(252, 1067), "look": 0.6, "lift": 78.0, "zone": "floor", "from": Vector2(330, 1290), "click": [Vector2(353, 1085), Vector2(339, 1113), Vector2(302, 1133), Vector2(252, 1141), Vector2(202, 1133), Vector2(165, 1113), Vector2(151, 1085), Vector2(165, 1057), Vector2(202, 1037), Vector2(252, 1029), Vector2(302, 1037), Vector2(339, 1057)]},
		{"id": "pouf2", "at": Vector2(153, 1173), "look": 0.6, "lift": 104.0, "zone": "floor", "from": Vector2(110, 1430), "click": [Vector2(227, 1211), Vector2(215, 1242), Vector2(183, 1264), Vector2(140, 1273), Vector2(97, 1264), Vector2(65, 1242), Vector2(53, 1211), Vector2(65, 1180), Vector2(97, 1158), Vector2(140, 1149), Vector2(183, 1158), Vector2(215, 1180)]},
		{"id": "teal", "at": Vector2(286, 1224), "look": 0.5, "lift": 110.0, "zone": "floor", "from": Vector2(230, 1470), "click": [Vector2(378, 1267), Vector2(366, 1299), Vector2(332, 1323), Vector2(286, 1331), Vector2(239, 1323), Vector2(206, 1299), Vector2(193, 1267), Vector2(206, 1235), Vector2(239, 1211), Vector2(286, 1203), Vector2(332, 1211), Vector2(366, 1235)]},
		{"id": "gold", "at": Vector2(487, 1319), "look": 0.4, "lift": 105.0, "zone": "floor", "from": Vector2(640, 1480), "click": [Vector2(599, 1351), Vector2(584, 1385), Vector2(543, 1409), Vector2(487, 1418), Vector2(431, 1409), Vector2(390, 1385), Vector2(375, 1351), Vector2(390, 1317), Vector2(431, 1293), Vector2(487, 1284), Vector2(543, 1293), Vector2(584, 1317)]},
		{"id": "quilt2", "at": Vector2(890, 1379), "look": 0.3, "lift": 88.0, "zone": "floor", "from": Vector2(740, 1470), "click": [Vector2(979, 1393), Vector2(967, 1427), Vector2(934, 1451), Vector2(889, 1460), Vector2(844, 1451), Vector2(811, 1427), Vector2(799, 1393), Vector2(811, 1359), Vector2(844, 1335), Vector2(889, 1326), Vector2(934, 1335), Vector2(967, 1359)]},
		{"id": "red", "at": Vector2(1060, 1316), "look": 0.2, "lift": 122.0, "zone": "floor", "from": Vector2(1215, 1440), "click": [Vector2(1158, 1358), Vector2(1145, 1394), Vector2(1109, 1421), Vector2(1060, 1431), Vector2(1011, 1421), Vector2(975, 1394), Vector2(962, 1358), Vector2(975, 1322), Vector2(1011, 1295), Vector2(1060, 1285), Vector2(1109, 1295), Vector2(1145, 1322)]},
		{"id": "pouf_r", "at": Vector2(2276, 927), "look": -0.5, "lift": 84.0, "zone": "floor", "from": Vector2(2130, 1000), "click": [Vector2(2377, 952), Vector2(2364, 981), Vector2(2327, 1003), Vector2(2276, 1011), Vector2(2226, 1003), Vector2(2189, 981), Vector2(2176, 952), Vector2(2189, 923), Vector2(2226, 901), Vector2(2276, 893), Vector2(2327, 901), Vector2(2364, 923)]},
		{"id": "pillow_r", "at": Vector2(2383, 1025), "look": -0.5, "lift": 64.0, "zone": "floor", "from": Vector2(2400, 1150), "click": [Vector2(2492, 1029), Vector2(2477, 1058), Vector2(2436, 1080), Vector2(2380, 1088), Vector2(2324, 1080), Vector2(2283, 1058), Vector2(2268, 1029), Vector2(2283, 1000), Vector2(2324, 978), Vector2(2380, 970), Vector2(2436, 978), Vector2(2477, 1000)]},
		{"id": "bmo", "at": Vector2(1957, 1039), "look": -0.3, "lift": 228.0, "zone": "floor", "from": Vector2(1790, 1290), "click": [Vector2(2069, 1043), Vector2(2054, 1064), Vector2(2013, 1079), Vector2(1957, 1085), Vector2(1901, 1079), Vector2(1860, 1064), Vector2(1845, 1043), Vector2(1860, 1022), Vector2(1901, 1007), Vector2(1957, 1001), Vector2(2013, 1007), Vector2(2054, 1022)]}],
	"exits": [
		# back over the lower edge of the picture; the arrow in the corner leads there
		{"id": "back", "to": "kitchen", "at": "tree", "kind": "fade", "runs": true, "zone": "floor", "foot": Vector2(1560, 1480), "out": [1570, 1790, 1790], "click": [], "glow": [], "way": 0.0, "land": Vector2(1500, 1330)}],
	"fronts": [
		{"id": "table", "base": 760.0, "poly": [Vector2(400, 673), Vector2(455, 666), Vector2(456, 654), Vector2(463, 650), Vector2(486, 649), Vector2(487, 664), Vector2(498, 665), Vector2(515, 659), Vector2(523, 680), Vector2(525, 700), Vector2(493, 703), Vector2(493, 760), Vector2(481, 763), Vector2(472, 759), Vector2(473, 708), Vector2(425, 693), Vector2(426, 735), Vector2(418, 739), Vector2(409, 734), Vector2(409, 690), Vector2(401, 683)]},
		{"id": "armchair", "base": 945.0, "poly": [Vector2(521, 685), Vector2(530, 675), Vector2(548, 669), Vector2(565, 669), Vector2(585, 665), Vector2(620, 660), Vector2(660, 659), Vector2(683, 661), Vector2(700, 651), Vector2(715, 650), Vector2(733, 663), Vector2(740, 685), Vector2(741, 715), Vector2(738, 765), Vector2(770, 768), Vector2(800, 775), Vector2(823, 781), Vector2(836, 798), Vector2(836, 810), Vector2(823, 833), Vector2(821, 890), Vector2(811, 899), Vector2(812, 928), Vector2(801, 928), Vector2(798, 903), Vector2(680, 930), Vector2(673, 935), Vector2(673, 963), Vector2(659, 964), Vector2(655, 934), Vector2(588, 905), Vector2(585, 925), Vector2(575, 928), Vector2(570, 923), Vector2(570, 899), Vector2(564, 890), Vector2(558, 850), Vector2(543, 775), Vector2(525, 715)]},
		{"id": "pouf_r", "base": 985.0, "poly": [Vector2(2173, 945), Vector2(2180, 920), Vector2(2203, 903), Vector2(2235, 894), Vector2(2280, 890), Vector2(2325, 894), Vector2(2358, 908), Vector2(2375, 928), Vector2(2381, 955), Vector2(2378, 965), Vector2(2350, 973), Vector2(2315, 988), Vector2(2290, 1011), Vector2(2250, 1009), Vector2(2215, 1000), Vector2(2185, 980), Vector2(2174, 963)]},
		{"id": "pillow_r", "base": 1068.0, "poly": [Vector2(2259, 1030), Vector2(2265, 1025), Vector2(2280, 1025), Vector2(2300, 1003), Vector2(2325, 985), Vector2(2370, 970), Vector2(2381, 963), Vector2(2388, 968), Vector2(2410, 975), Vector2(2450, 990), Vector2(2478, 1011), Vector2(2495, 1011), Vector2(2499, 1016), Vector2(2494, 1021), Vector2(2480, 1025), Vector2(2455, 1050), Vector2(2425, 1068), Vector2(2405, 1078), Vector2(2403, 1089), Vector2(2397, 1092), Vector2(2390, 1088), Vector2(2385, 1080), Vector2(2350, 1075), Vector2(2310, 1060), Vector2(2280, 1036), Vector2(2263, 1035)]},
		{"id": "stool", "base": 1094.0, "poly": [Vector2(465, 1020), Vector2(473, 1009), Vector2(495, 1003), Vector2(530, 1002), Vector2(555, 1008), Vector2(566, 1020), Vector2(565, 1031), Vector2(558, 1039), Vector2(569, 1090), Vector2(565, 1095), Vector2(555, 1094), Vector2(545, 1045), Vector2(531, 1046), Vector2(534, 1076), Vector2(526, 1080), Vector2(518, 1076), Vector2(518, 1105), Vector2(510, 1108), Vector2(502, 1104), Vector2(503, 1046), Vector2(487, 1044), Vector2(481, 1090), Vector2(473, 1094), Vector2(465, 1089), Vector2(473, 1040), Vector2(465, 1031)]},
		{"id": "pouf1", "base": 1120.0, "poly": [Vector2(89, 1085), Vector2(98, 1055), Vector2(120, 1039), Vector2(155, 1030), Vector2(190, 1028), Vector2(225, 1033), Vector2(260, 1045), Vector2(278, 1065), Vector2(282, 1088), Vector2(275, 1110), Vector2(258, 1125), Vector2(245, 1135), Vector2(215, 1140), Vector2(185, 1143), Vector2(145, 1139), Vector2(113, 1125), Vector2(95, 1105)]},
		{"id": "quilt1", "base": 1200.0, "poly": [Vector2(145, 1180), Vector2(150, 1173), Vector2(165, 1172), Vector2(173, 1158), Vector2(193, 1143), Vector2(218, 1133), Vector2(238, 1120), Vector2(241, 1115), Vector2(253, 1114), Vector2(259, 1120), Vector2(280, 1125), Vector2(305, 1131), Vector2(330, 1145), Vector2(345, 1156), Vector2(360, 1158), Vector2(359, 1165), Vector2(348, 1169), Vector2(335, 1183), Vector2(315, 1198), Vector2(295, 1209), Vector2(271, 1216), Vector2(269, 1230), Vector2(261, 1236), Vector2(256, 1230), Vector2(254, 1220), Vector2(220, 1213), Vector2(190, 1200), Vector2(165, 1186), Vector2(153, 1187)]},
		{"id": "box", "base": 1243.0, "poly": [Vector2(1845, 1030), Vector2(1853, 1024), Vector2(1980, 1005), Vector2(2066, 1039), Vector2(2068, 1133), Vector2(2075, 1133), Vector2(2078, 1145), Vector2(2091, 1163), Vector2(2090, 1175), Vector2(2100, 1185), Vector2(2099, 1205), Vector2(2100, 1220), Vector2(2088, 1221), Vector2(2078, 1208), Vector2(2068, 1205), Vector2(2067, 1228), Vector2(2055, 1234), Vector2(1950, 1263), Vector2(1935, 1264), Vector2(1878, 1236), Vector2(1855, 1263), Vector2(1848, 1265), Vector2(1833, 1260), Vector2(1833, 1250), Vector2(1839, 1238), Vector2(1836, 1228), Vector2(1840, 1203), Vector2(1793, 1178), Vector2(1789, 1160), Vector2(1795, 1151), Vector2(1803, 1153), Vector2(1806, 1168), Vector2(1834, 1181), Vector2(1833, 1125), Vector2(1835, 1120), Vector2(1834, 1110), Vector2(1838, 1104), Vector2(1845, 1106)]},
		{"id": "chair", "base": 1285.0, "poly": [Vector2(374, 1065), Vector2(378, 1060), Vector2(388, 1059), Vector2(393, 1065), Vector2(394, 1075), Vector2(430, 1090), Vector2(433, 1084), Vector2(443, 1082), Vector2(450, 1088), Vector2(456, 1150), Vector2(483, 1151), Vector2(515, 1158), Vector2(540, 1173), Vector2(550, 1188), Vector2(555, 1200), Vector2(553, 1213), Vector2(548, 1218), Vector2(557, 1288), Vector2(550, 1293), Vector2(540, 1290), Vector2(532, 1223), Vector2(499, 1228), Vector2(500, 1258), Vector2(493, 1260), Vector2(484, 1256), Vector2(481, 1231), Vector2(466, 1236), Vector2(460, 1313), Vector2(453, 1317), Vector2(443, 1313), Vector2(444, 1236), Vector2(408, 1218), Vector2(403, 1275), Vector2(395, 1280), Vector2(385, 1275), Vector2(390, 1203), Vector2(384, 1195), Vector2(386, 1183), Vector2(390, 1180), Vector2(381, 1115)]},
		{"id": "bench", "base": [580.0, 1285.0, 780.0, 1340.0], "poly": [Vector2(566, 1207), Vector2(645, 1175), Vector2(700, 1191), Vector2(847, 1237), Vector2(848, 1252), Vector2(836, 1264), Vector2(843, 1322), Vector2(834, 1327), Vector2(825, 1322), Vector2(814, 1271), Vector2(780, 1289), Vector2(781, 1357), Vector2(768, 1361), Vector2(755, 1354), Vector2(757, 1292), Vector2(700, 1269), Vector2(658, 1262), Vector2(658, 1270), Vector2(645, 1272), Vector2(636, 1266), Vector2(637, 1250), Vector2(606, 1237), Vector2(600, 1292), Vector2(588, 1299), Vector2(576, 1294), Vector2(585, 1231), Vector2(567, 1222)]},
		{"id": "pouf2", "base": 1338.0, "poly": [Vector2(55, 1300), Vector2(61, 1275), Vector2(80, 1253), Vector2(110, 1240), Vector2(150, 1236), Vector2(195, 1239), Vector2(225, 1250), Vector2(245, 1268), Vector2(251, 1290), Vector2(215, 1303), Vector2(195, 1325), Vector2(186, 1350), Vector2(188, 1361), Vector2(150, 1365), Vector2(115, 1359), Vector2(83, 1345), Vector2(63, 1325)]},
		{"id": "teal", "base": 1398.0, "poly": [Vector2(185, 1350), Vector2(193, 1328), Vector2(215, 1303), Vector2(245, 1291), Vector2(280, 1287), Vector2(320, 1289), Vector2(355, 1302), Vector2(378, 1323), Vector2(385, 1353), Vector2(380, 1378), Vector2(363, 1400), Vector2(340, 1415), Vector2(300, 1424), Vector2(270, 1424), Vector2(235, 1416), Vector2(208, 1400), Vector2(190, 1375)]},
		{"id": "red", "base": 1420.0, "poly": [Vector2(960, 1352), Vector2(965, 1327), Vector2(985, 1302), Vector2(1015, 1289), Vector2(1060, 1283), Vector2(1100, 1288), Vector2(1135, 1305), Vector2(1155, 1327), Vector2(1163, 1357), Vector2(1161, 1385), Vector2(1150, 1407), Vector2(1125, 1425), Vector2(1090, 1435), Vector2(1055, 1437), Vector2(1020, 1430), Vector2(990, 1415), Vector2(970, 1392), Vector2(961, 1372)]},
		{"id": "quilt2", "base": 1437.0, "poly": [Vector2(781, 1390), Vector2(788, 1381), Vector2(803, 1380), Vector2(818, 1360), Vector2(840, 1340), Vector2(870, 1325), Vector2(889, 1317), Vector2(893, 1307), Vector2(900, 1304), Vector2(908, 1307), Vector2(911, 1315), Vector2(940, 1320), Vector2(965, 1330), Vector2(960, 1352), Vector2(963, 1377), Vector2(974, 1405), Vector2(990, 1417), Vector2(970, 1435), Vector2(935, 1452), Vector2(934, 1467), Vector2(928, 1472), Vector2(920, 1467), Vector2(915, 1455), Vector2(885, 1447), Vector2(855, 1437), Vector2(825, 1420), Vector2(805, 1398), Vector2(790, 1397)]},
		{"id": "gold", "base": 1485.0, "poly": [Vector2(370, 1440), Vector2(375, 1415), Vector2(398, 1393), Vector2(430, 1379), Vector2(480, 1373), Vector2(525, 1374), Vector2(565, 1384), Vector2(593, 1405), Vector2(604, 1433), Vector2(603, 1458), Vector2(590, 1483), Vector2(560, 1500), Vector2(515, 1511), Vector2(470, 1511), Vector2(425, 1500), Vector2(390, 1480), Vector2(374, 1460)]}],
}

const ALL := {"street": STREET, "store": STORE, "kitchen": KITCHEN, "living": LIVING, "bedroom": BEDROOM, "tree": TREE}
## The floors one above the other; the New Year room is not one of them: НЕПТР, the snail and Jake do not come there.
const ORDER := ["street", "store", "kitchen", "living", "bedroom"]


static func exit_of(place: String, id: String) -> Dictionary:
	for e: Dictionary in ALL[place]["exits"]:
		if e["id"] == id:
			return e
	return Flight.exit_of(place, id)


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


## Do those in this zone lie: on Finn's bed, on Jake's ("bed2"), on the rug of the New Year room?
static func lies(zone: String) -> bool:
	return zone.begins_with("bed")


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
