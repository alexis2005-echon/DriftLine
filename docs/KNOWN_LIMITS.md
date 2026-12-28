# Known limits

Accepted for the offline game. Both must be solved before any online leaderboard, PvP or shared economy.

## STAB-02: a clock set forward pays again

Daily login and daily challenge rewards use the phone's date. Setting it back pays nothing, but
setting it forward one day at a time claims them again. There is no trusted clock offline.

**Before going online:** take the date from a server and check claims there.

## STAB-03: the save signature can be forged

`scripts/logic/save_seal.gd` signs saves with a key that ships inside the APK. It catches damaged or
hand-edited files, not a determined cheat.

**Before going online:** never trust a local save total or signature; recompute or verify on a server.
