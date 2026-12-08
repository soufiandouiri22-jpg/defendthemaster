# League of Legends reference: ranked, mastery and levels

Researched in October 2026 (web search of the League of Legends Wiki pages on ranked, champion mastery and summoner
level, and Riot's patch notes) as the model for Defend The Master's ranked ladder, hero mastery and account level.
Mechanics only: no names, art or text are taken over. The numbers we use live in `src/shared/Config.luau`
(`Config.Ranked`, `Config.Mastery`, `Config.Account`, `Config.Rewards.Grades`).

## Ranked

| League | Defend The Master |
| --- | --- |
| About +/-20 LP a game when the rating matches the rank; above it more for a win and less for a loss, roughly 10 to 30 | `Win`/`Loss` 20, `Swing` 10 per `SwingPer` 20 rating points apart, clamped to +/-10 |
| 5 placement games, no LP lost in them, placed at most in Diamond III | `Placements` 5 (rating moves at double K), placed at most at `PlaceCap` (tier 7, division 3) |
| 100 LP a division, the surplus carries over on promotion | the same; promotion loops while LP >= 100 |
| Losing below 0 LP inside a tier drops a division with the LP carried over | the same (`+100` into the division below) |
| A new tier gives a demotion shield for some games, only after promoting into it | `Shield` 10 games, set only when the tier rose |
| Dropping out of a tier lands on 25, 50 or 75 LP after the hidden rating | `DemoteLp` {25, 50, 75}, chosen in `DemoteBand` 100 rating steps |
| Annual soft reset of at least 4 divisions, then placements again with a ceiling | `Reset` 4 divisions; the lowered rank is the placements' ceiling |
| Ranked opens at account level 30, with 20 champions and 10 normal games | owner's choice: account level 15 (`Level`) and 10 Quick Play games (`QuickPlays`); 8 heroes (`Heroes`) once that many exist |
| Unplaced players show as unranked and are not on the ladder | `Ranks.placed`; the ladder and the rank attributes skip them |
| Each tier's emblem is a gem in a frame that grows with the tier (wings, crowns) | each tier's `Crest` (layers by `Tools/rank_crests.py`, `RankEmblem`); it stands still and only moves when won (owner, 2026-12-06) |
| A new tier or the placements' end gets a full-screen ceremony after the game: the emblem builds up and lights up, then the new rank | the same once back in the menu, as League's client shows it after the game (`Lobby.Promotion`, `RankEmblem.ceremony`; owner, 2026-12-06), kept in the profile until seen (`data.Promotion`); the end screen and a division up only say PROMOTED or PLACED in the rewards band |

Distribution reference: Gold is the largest tier; Diamond and up about 4.65% of players, Master and up about 0.73%.

## Champion mastery (our hero mastery)

- Levels have no cap. Points to each level: level 2 1,800; level 3 4,200; level 4 6,600; level 5 9,000; level 6
 10,000; every level from 7 on 11,000. Level 10 takes 75,600 points in all (`Config.Mastery.Steps`).
- From level 5 a level also asks Marks of Mastery: 1 for levels 5 to 9, 2 from level 10 (`MarksFrom`, `MarksTop`).
- Marks come from the season's milestone track: one game at A- (1 mark), again A- (1), one at S- (2), again S- (2),
 then two games at S- per mark, repeating. Track and unused marks reset each season (`Track`, `Bonus`).
- Points per game follow the grade and the result. Ours: S 600, A 500, B 400, C 300, D 200, +/-30 for a + or - grade,
 +100 for a win (`Points`, `Sign`, `Win`). Measured with `Shared.Mastery` (2026-10-28): grades in turn B, A, A-, S-
 with half the games won reach level 5 after 41 games, 9 after 121 and 10 after 142. A player who never gets an S-
 earns only the two A- marks a season and stops at level 6 until the next season, as in League.
- A crest per level 1 to 10, after that the level on the plate; level 10 gives the hero's title
 (`Title` 10, `Assets.MasteryCrests`).
- 15 grades, S+ to D- (`Config.Rewards.Grades`, shown with `Assets.GradeSeals`).

## Levels

- The account (summoner) level has no cap: the XP a level asks rises to a plateau and then stays the same
 (`Config.Account`: 300 for level 2, +50 a level up to level 30, then flat).
- The champion's level inside a match (1 to 18 in League) is separate from mastery and resets every game. Ours runs to
 `Config.Progress.MaxLevel` 12 and resets every match as well.

## Leavers, AFK and dodging (built)

Researched on 2026-12-04 (Riot Games Support's "Away From Keyboard (AFK) FAQ" and "Queue Dodging", both updated
2026-06-02; the League of Legends Wiki's LeaverBuster, Queue dodging, Surrendering and Rank pages; patch 26.7) as the
model for what happens to a player who leaves a match (owner, 2026-12-04: take League's system over as it is). Where
Riot publishes no number, the column on the right says so and gives our own pick.

### Leaving and going AFK during the fight

| League | Defend The Master |
| --- | --- |
| Idle without input: a warning at 3 minutes, removed from the game at 5; a removed or disconnected player is flagged a leaver | the same at half the time, as our matches last 10 to 15 minutes against League's 25 to 35 (owner, 2026-12-04): a warning at 1.5 minutes, removed at 2.5, from the buy phase on; leaving counts from the draft on (see below); meanwhile, as now, a bot plays his hero (League leaves the champion standing) |
| A leaver can come back as long as the game runs; back to finish it and his team wins, he has no penalty; not back, or the game lost, the penalty comes at its end | the same: coming back he takes his hero over from the bot |
| A leave always counts as a loss for him, even when his team wins; no XP for that game | the same (already a ranked loss and no end-of-match rewards today) |
| Ranked: besides the loss, less LP for the next several ranked games, on wins and losses; Riot gives no numbers | our pick: 5 LP less on a win and 5 more on a loss for the next 3 ranked games |
| Ranked teammates of a verified leaver who lose get their LP back in full (since patch 26.7), at most once a week, not when he is in their party, never a promotion | the same, without a report: the leaver flag itself is the proof |
| A game where every player left, or that never ended, gives no penalty | the same: the strike and the loss are written as he leaves (his profile goes with him), and the lobby settles them once the match is over: only a match that ended keeps a verdict ("MatchVerdicts"); without one all of it is taken back, and he is told |

### The penalty ladder (LeaverBuster)

A warning first, never a penalty straight away; each further leave raises the tier by one, with a notice every time.

| Tier | League | Lasts |
| --- | --- | --- |
| 0 | 1 minute queue delay | 1 game |
| 1 | 5 minute queue delay | 5 games |
| 2 | 10 minute queue delay | 5 games |
| 3 | 15 minute queue delay | 5 games |
| 4 | 24 hour queue lockout, then tier 3 | 1 game |
| 5 | 3 day queue lockout, then tier 3 | 1 game |
| 6 | 7 day queue lockout, then tier 3 | 1 game |
| 7 | 2 week queue lockout, then tier 3 | 1 game |

- A queue delay starts when he first tries to search; cancelling before it ran out starts it over.
- A game counts off a delay only when it lasted 10 minutes (about a third of League's game; ours: 5 minutes) and he
 was not flagged in it; a remade game does not count.
- Lockouts can only be waited out; after one he is at tier 3.
- Every matchmade queue (Quick Play and Ranked), never custom games or Studio's test ground. Riot treats ranked leaves
 more severely without saying how; our pick: the same ladder.
- How fast a tier falls back without leaves Riot does not publish; our pick: one tier down after 14 days without a leave.

### Leaving the draft (dodging)

League's dodge (6 minutes, then 30, then 12 hours, and 5 or 15 LP in ranked) exists because leaving champion select
ends it for all ten, who search again. Our draft runs in the match's server and a bot takes the leaver's place, so
nobody searches again (owner, 2026-12-04): leaving the draft is a leave as any other, on the ladder above.

### Where it is built

- `Config.Leavers` and `Shared/Leavers.luau`: the times, the ladder and the player's record (`Profile.Data.Leaver`).
- `server/LeaverService.luau`: idle detection (input from `client/LeaverView.luau`, or the hero walking), the
 warning and the removal, and everyone's "left" and "back" notices.
- `server/MatchEnd.luau`: the strike and the loss as he leaves (from the loading screen on), taken back when he came
 back and his team won; the ranked LP penalty, the teammates' weekly LP refund, and counting off the delayed searches.
- `server/BotService.luau`: the bot that plays on for him takes his hero with its gold, level, ranks, items and score,
 where he stood, and gives it all back as he comes back (`HeroService.arrive`); `DraftService` gives back his place.
- `server/QueueService.luau` and `client/Lobby/PlayPage.luau`: the lockout refused, the delay counted down before the
 party's search (its longest), and RECONNECT while his match runs (`Profile.Data.Match`, checked against the match's
 record, which the match server keeps alive, `MatchSetup`). `client/MatchEndView.luau` shows the delay on Play Again.

### Remake and surrender

- League's /remake (a vote from 0:55 to 2:25 once an ally was idle or gone 55 seconds, 2 yes votes in a 4v5; nobody but
 the leaver loses) and its surrender (from 15 minutes; from 3:30 with an AFK ally, all voting yes) exist because his
 team plays a man down. Ours never does, a bot takes his place: not taken over unless the owner wants them.

## Chat (built)

League's in-game chat (owner, 2026-12-07: League-style, without quick messages or pings), in Roblox's
platform-integrated chat, which every Roblox game must use from May 2027: Roblox shows and sends the messages in its
own window (`TextChannelWindow`), and code can no longer read their text, send them or open the typing line.

| League | Defend The Master |
| --- | --- |
| A team channel and an all channel for both teams in a match | the same, without a frame or background behind the messages: in the bottom left, over the hero's panel and gliding over the crown's and the key's pills, with Team and All in a bar as Roblox's own typing line (its dark, its lettering); a red dot on a tab with unread messages, and the answers of `/mute` in a bar beside them |
| Enter types to the team, Shift+Enter to all, `/all` and `/team` switch | Enter opens on Team, Shift+Enter on All, then a click on the window's line starts typing (Roblox lets no key focus it); while the chat is gone a "Press Enter to chat" bar stands where its line was; `/team` (`/t`), `/all` (`/a`) and in the lobby `/party` (`/p`) switch the tab |
| Esc closes the chat | Esc is Roblox's own menu: sending, Enter again or a click outside closes it |
| The chat fades when nobody talks | closed, it stays until 10 seconds without a message and then goes, its tabs and Roblox's window always together |
| All chat can be turned off in the settings | ALL CHAT in the settings (Interface), and CHAT to hide it all |
| Mute a player from the scoreboard or with `/mute` | MUTE on his row of the scoreboard (the mouse is free while Tab is held) and `/mute` / `/unmute`, kept by the server while both are in it |
| Champion select has only the team's chat | ALL can't be written in during the draft (Phase Draft or Ready); the versus screen hides the chat |
| The client's party chat | Party and All (the whole lobby server) in the lobby, right of the party panel; not on the welcome screen |

Built in `server/ChatService.luau` (the channels, who is in them, the mutes and the commands; Roblox's own `/team`,
`/whisper`, `/mute` and `/unmute` are off) and `client/Chat.luau` (the tabs, the notices, the hint and Roblox's windows), with
the MUTE buttons in `client/Scoreboard.luau`.

## Touch controls (built)

Wild Rift's controls (League of Legends on phones) on our own gameplay (owner, 2026-12-08): the over-the-shoulder
camera and the crosshair stay as with a mouse, the buttons are in the HUD's own look. On a phone or tablet (touch and
no keyboard; in Studio the Workspace attribute `TestTouch`) Roblox's own touch controls are off and ours are on.

| Wild Rift | Defend The Master |
| --- | --- |
| A floating joystick under the left thumb | the same, or fixed where the HUD has it (JOYSTICK in the settings); it moves the hero as WASD does |
| The camera follows the champion | a finger dragged anywhere else turns the camera, at TOUCH CAMERA SPEED |
| A big attack button in the bottom right, held to keep attacking | the same: held, the combo keeps swinging; dragged, it turns the camera; through a scope it fires |
| The abilities round it: tapped they cast at the best target, held and dragged they aim, let go on the cancel zone to cancel | the same for M2, E and the ultimate R, the hold showing the ability's own indicator and turning the camera; let go on the X over them, nothing is cast |
| Target priority in the settings (closest, lowest HP %, lowest HP) | TAP AIMING: Auto picks the foe in a cone in front, by AUTO AIM PICKS; Crosshair casts where you aim, the camera slowing a little over a foe |
| A gold + over an ability while a point may go there | the same (as the keys 1, 2, 3); the ranks as pips under each ability |
| Flash, recall and the item buttons beside the attack | the dash, the potion (with its count) and the jump |
| The shop opens from the gold, with a recommended item beside it | a tap on the gold opens the armory where it may be opened; the card beside it buys the build's next item |
| The scoreboard, chat and emotes in the top right | the same, with a red dot on the chat for unread messages; the chat stands in the top middle while open |
| The HUD editor in the settings | EDIT TOUCH HUD: drag every button, size the one picked, move all in from the sides (EDGE), RESET; saved with the settings |

The menu stays the desktop menu, as Fortnite's does on phones: scaled to the screen (`UiStyle.fit`), a finger held on a hero
opens his attacks' card, and the tips and hints show the buttons to tap instead of the keys.

Built in `client/Touch.luau` (touch or not, the touch scale), `client/TouchHud.luau` (the joystick, the look, the buttons),
`client/TouchAim.luau` (the aim help), `client/TouchLayout.luau` (where the buttons stand, the HUD editor) and the touch
calls in `client/HeroControls.luau`, `client/HeroCamera.luau`, `client/AbilityBar.luau`, `client/ItemBar.luau`,
`client/Shop.luau`, `client/Scoreboard.luau`, `client/EmoteControls.luau` and `client/Chat.luau`; the settings in
`shared/Profile.luau` and `client/Lobby/SettingsPage.luau`.
