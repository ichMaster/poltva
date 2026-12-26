"""The plan that Yurchyk draws, in the measure of the map that she gets, player/player_map_places.gd: one
plan for each floor, the way in on the left. It is on his board (small_things.py) and on the sheet in his
hands (figures/map_texture.py). At the end of the middle tier stands what everybody says of the boarded
place there, a broken outline, and nobody has told him more."""

WIDTH, HEIGHT = 1590, 860
TUNNEL, FOOTBRIDGE = (46, 632, 216, 714), (216, 620, 336, 726)
BELL_ROOM = (186, 231, 336, 339)
QUAYS = (336, 515, 1299, 831)
# The left and the right gallery of the top, the middle and the lowest tier.
TIERS = [(368, middle + side - 24, 1267, middle + side + 24) for middle in (101, 259, 417) for side in (-38, 38)]
PLACES = [TUNNEL, FOOTBRIDGE, BELL_ROOM, QUAYS, *TIERS]
CANAL = (216, 620, 1299, 726)
UNKNOWN = [[(1312, 262), (1330, 238), (1366, 226)], [(1392, 219), (1446, 224), (1470, 214)], [(1502, 222), (1532, 232)],
           [(1310, 304), (1322, 330), (1350, 344)], [(1378, 350), (1424, 342), (1448, 352)]]
# Three boards over the door at the end of the right gallery of the middle tier.
BOARDS = [[(1282, 276), (1320, 280)], [(1280, 286), (1322, 284)], [(1283, 294), (1319, 297)]]

_GALLERIES = {tier: [[(420, middle + side), (1200, middle + side)] for side in (-26, 26)]
              for tier, middle in (("top", 101), ("middle", 259), ("lowest", 417))}
_BELL = [(376, 285), (292, 285)]
_IN, _BANKS = [(70, 673), (330, 673)], [[(368, 673), (368, 594), (1190, 594)], [(368, 673), (368, 752), (1190, 752)]]
_FERRY = [(822, 673), (712, 684)]
_UPPER = [*_GALLERIES["top"], *_GALLERIES["middle"], _BELL]
# The ways that are open in each water. The last piece of a way of WITH_ARROW ends in an arrow.
WAYS = {"working": [*_UPPER, *_GALLERIES["lowest"], *_BANKS, _IN, _FERRY], "drought": [*_UPPER, *_GALLERIES["lowest"], *_BANKS, _IN],
        "surge": _UPPER}
WITH_ARROW = [_IN, _FERRY, _BELL]
