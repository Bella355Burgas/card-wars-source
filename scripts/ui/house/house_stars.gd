extends RefCounted
## Made by tests/house_night_bake.gd: the stars over the house, x, y, radius.
const ALL := [
	Vector3(1720, 372, 3.0), Vector3(101, 83, 2.7), Vector3(87, 176, 1.6), Vector3(1183, 285, 1.4), Vector3(1295, 151, 3.0), Vector3(57, 334, 2.5), Vector3(624, 316, 1.1), Vector3(1547, 20, 1.4),
	Vector3(418, 238, 2.5), Vector3(432, 65, 2.7), Vector3(240, 405, 3.0), Vector3(145, 405, 1.4), Vector3(1573, 83, 1.5), Vector3(1434, 559, 1.5), Vector3(1791, 323, 2.0), Vector3(1750, 564, 1.5),
	Vector3(79, 412, 1.5), Vector3(1157, 195, 1.1), Vector3(144, 341, 1.2), Vector3(386, 65, 1.8), Vector3(336, 439, 1.7), Vector3(307, 342, 1.6), Vector3(1410, 257, 1.1), Vector3(20, 35, 2.0),
	Vector3(1524, 514, 1.9), Vector3(720, 306, 1.1), Vector3(1070, 10, 1.2), Vector3(1676, 453, 1.8), Vector3(929, 63, 1.8), Vector3(1479, 149, 1.3), Vector3(137, 10, 1.3), Vector3(1640, 25, 1.6),
	Vector3(1643, 101, 1.7), Vector3(1135, 13, 1.4), Vector3(1863, 94, 1.7), Vector3(1529, 603, 1.4), Vector3(477, 35, 1.2), Vector3(750, 179, 1.5), Vector3(1707, 60, 1.5), Vector3(604, 225, 1.9),
	Vector3(1869, 181, 1.6), Vector3(1856, 534, 1.3), Vector3(1765, 198, 1.2), Vector3(430, 125, 1.8), Vector3(1876, 339, 1.1), Vector3(1327, 81, 1.6), Vector3(17, 246, 1.6), Vector3(1372, 220, 1.3),
	Vector3(689, 264, 1.1), Vector3(1594, 186, 1.7), Vector3(1434, 99, 2.5), Vector3(513, 358, 2.8), Vector3(1756, 81, 1.6), Vector3(1645, 578, 1.5), Vector3(792, 75, 1.7), Vector3(521, 125, 1.8),
	Vector3(1768, 506, 1.7), Vector3(1452, 489, 1.5), Vector3(475, 460, 1.6), Vector3(1546, 414, 2.6), Vector3(498, 241, 1.4), Vector3(374, 11, 1.9), Vector3(350, 617, 1.7), Vector3(631, 15, 1.6),
	Vector3(1088, 97, 2.8), Vector3(1590, 371, 1.2), Vector3(1153, 68, 1.5), Vector3(462, 366, 1.3), Vector3(661, 394, 3.2), Vector3(1686, 232, 2.0), Vector3(1176, 121, 2.7), Vector3(214, 468, 2.0),
	Vector3(1852, 27, 1.4), Vector3(214, 525, 1.5), Vector3(1142, 450, 1.3), Vector3(20, 138, 2.0), Vector3(1676, 295, 1.7), Vector3(736, 12, 1.9), Vector3(1538, 179, 2.7), Vector3(692, 579, 1.2),
	Vector3(98, 221, 1.7), Vector3(1441, 380, 1.2), Vector3(1394, 153, 1.8), Vector3(1769, 378, 1.4), Vector3(1577, 136, 1.4), Vector3(1482, 249, 1.4), Vector3(964, 27, 2.7), Vector3(1400, 433, 3.1),
	Vector3(1282, 68, 1.7), Vector3(331, 382, 1.5), Vector3(387, 311, 1.8), Vector3(1806, 60, 1.5), Vector3(568, 171, 1.9), Vector3(25, 517, 2.8), Vector3(32, 294, 1.3), Vector3(1484, 348, 1.2),
	Vector3(569, 285, 2.8), Vector3(1807, 269, 1.8), Vector3(1710, 511, 2.4), Vector3(1602, 467, 1.8), Vector3(1170, 534, 1.6), Vector3(1848, 290, 1.8), Vector3(1786, 10, 1.4), Vector3(892, 30, 1.3),
	Vector3(833, 11, 1.5), Vector3(1353, 400, 1.7), Vector3(1896, 438, 1.6), Vector3(1758, 148, 3.1), Vector3(1517, 288, 1.2), Vector3(1390, 494, 1.9), Vector3(26, 201, 1.9), Vector3(1656, 170, 2.7),
	Vector3(1845, 583, 1.4), Vector3(1461, 197, 1.3), Vector3(1016, 28, 1.6), Vector3(786, 145, 1.7), Vector3(1370, 611, 2.6), Vector3(67, 259, 1.2), Vector3(406, 513, 1.6), Vector3(1042, 103, 2.9)]
