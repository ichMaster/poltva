# Poltva: Dry Ford level design

Dec 24, 2026

This document describes the level: the place, its zones, the people in it, the story and the mechanics. How the player perceives and controls all this is in [UX.md](UX.md). How it is built is in [Architecture.md](Architecture.md). Why it exists is in [Vision.md](Vision.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## The station

Dry Ford is the brick hall of an old storm drain beneath Lviv, where about two hundred people live above a canal.

**Time and reason.** The year is 2091. In 2028 a nuclear war began in Ukraine and destroyed the cities. Why it began and who began it nobody remembers any more: those who remembered died of radiation long ago. In Lviv people went down into the old tunnel of the Poltva, the river that the city had hidden under stone, because there is still water there, and began to live simply, as they once had in the city. There has been no light above for 63 years. Down here the water turns a wheel and the wheel gives light, and so Dry Ford came to be. The surge ledger was begun three years after the war and is sixty years old; Teofila keeps it, but she was not the first.

**The surface.** Everything there has died: no grass, no leaf, no light in a window. Who else has survived is unknown, and nobody has gone up for many years. Only a dull daylight and rain come down through the gratings of the street. Through the one at the start of the tunnel one sees the burnt-out front of a house without a roof, and over the second one lie only bare stones. People move from one settlement to another through the drains: the shut door behind the locked grate, where the level begins, leads to the next one, Old Mills, two days away through the drains. The heroine has come from there in the evening of the third night with the bell.

**The threat.** For a short time there have been rumours of something new that lives in the river: the feelers. The introduction neither speaks of it nor shows it, so that the first feeler is a surprise; the first to whisper about it are people of the station.

**Where Myroslava comes from.** She is a walker of Old Mills («Старі Млини»). Last year the water came there at night, and nobody gave a cry. Half of the people died, her family among them; she swam out, and since then she fears deep water. When word of the bell in Dry Ford reached those who are left, they sent her to have a look. At the footbridge the guard has heard of it: Old Mills is where people died last year. She says only that her family died too, and nothing of how. At the end it comes back: whoever rings the bell has done for these people what nobody did in Old Mills.

**Arrival.** First a bell carries out of the darkness, then comes the smell of soap and smoke, and far ahead the first yellow light appears. On the footbridge a guard stops the heroine and asks for today's water mark. A stranger would not know it, so the answer has to be read off the tunnel wall. Then he gives her the task.

**The hall.** A 14-metre vault rests on brick dark with damp. The canal runs down the middle, and three tiers of wooden decking hang above it on chains. When a surge starts, residents winch the lowest tier up by 0.7 metres, so it stays dry. The ladders from the quay no longer reach it then, and lids close its stairs.

**Close quarters.** Homes are divided by curtains of sailcloth and old raincoats, so silhouettes show through and every quarrel is heard. Debtors live at the bottom and those with power at the top. Laundry dries on ropes, boards creak underfoot, and the vault never stops dripping.

**Economy.** People farm fish in cages, grow watercress under lamps and boil soap. They pay with dry matches in sealed tubes.

**Light.** A water wheel powers the lamps. They burn bright at high water and barely glow in a drought, when the settlement sinks into darkness. The wheel turns faster the higher the water stands, and it stops once a surge has covered it. Then the lamps fail, except a few that keep glowing weakly, so that the way can be found.

**Two communities.** The Counters record the surges and believe the water has a language of its own. The Masons want to wall up the canal for good.

**Landmark.** On one wall children mark their height beside the water marks. The highest water mark is above every child's.

## Level layout

The seven zones form a loop: the player leaves the hall by the lower route and returns to it through the sluice.

| Zone | Size, m | What is here | What it does for the player |
| --- | --- | --- | --- |
| 1. Entrance tunnel | 60 × 4 | Darkness, water marks on the wall | Teaches movement, light and listening |
| 2. Guard footbridge | 10 × 6 | Gate, guard, lantern | First conversation and a test of attention |
| 3. Main hall | 45 × 18 | Canal, three tiers, market, a stove | Trade, rumours, quests |
| 4. Bell room | 6 × 6 | Bell, surge ledger | Start of the investigation |
| 5. Walled-up passage | 50 × 3 | Fresh brickwork, tracks, fish cages, deep pools, and between them a ford 0.5 m deep and 13 m long with one island and no dry way round it | Stealth and the first fight |
| 6. Sluice hall | 20 × 25, and 16 × 25 for the rooms beside it | Three gates with one red wheel, bell cable, eleven dark rooms of the old waterworks, the sluice of 1889 at the end of the settling chamber with its rusty wheel on a balcony high above it, the long tunnel back to the hall, Ostap's hut with a stove, the gangway, stairs to zone 7, a deep pool before the gates | Search, main fight, the choice |
| 7. Upper walkway | 40 × 2 | Narrow ledge above the canal | The way back during the surge |

The route through the zones:

```
1 Entrance tunnel → 2 Guard footbridge → 3 Main hall ↔ 4 Bell room
3 Main hall → canal bed (drought only) → 5 Walled-up passage → 6 Sluice hall
6 Sluice hall → stairs (open until the old sluice is) → 7 Upper walkway → 3 Main hall
6 Sluice hall → the balcony of the sluice → long tunnel (one way) → corridor of zone 5 → 3 Main hall
```

### Walls, doors and exits

- **The brickwork in zone 5** is thin and fresh. Hnat's Masons put it up to hide the passage to the sluice. It holds no water, and the player gets through a gap in it.
- **The Masons' dam** stands in the channel at the far end of the sluice hall, behind the gates, and holds back the water. It was never good masonry: it cracked in spring, and Hnat knows it. Since Ostap has shut off the water, the whole river presses against it. This is what breaks in stage 5.
- **The stairs from zone 6 to zone 7** are open in every water state, so the sluice hall always has an exit. After the old sluice has been opened the upper walkway behind them is blocked by fallen masonry, and the long tunnel is the exit then.
- **The long tunnel** is the other exit, for whoever opens the sluice. It begins beside the wheel, 6.2 metres up, where no water comes, runs 60 metres straight back towards the hall and bends to the corridor behind the thin brickwork. On its wall stands «НА СУХИЙ БРІД» with an arrow, once at the opening from the tank room and once more on the way to the wheel, so it is clear where it leads. Beside each of the two painted marks hangs an iron plate of the old waterworks, as rusty as the sluice itself, that says in Polish «DO ZAWORU ŚLUZY», to the valve of the sluice, with an arrow the other way, to the wheel. Nobody reads the plates aloud. One oil lantern burns near its beginning; after it the tunnel is dark to its end, and she needs her lamp. A drop of 2.3 metres into the corridor makes it a way back only: nobody climbs up there. At the end she runs into a wall: the old opening into the hall is bricked up. That is a surprise. Myroslava swears and then notices that the masonry is fresh and thin, at the latest when she comes back to it; nothing else on the screen tells what to do. The player has to think of the wrench. Behind the hole is no floor: she drops 0.6 metres into the water of the hall, which is 2.2 metres deep there, and sees the lantern of Hnat, who calls her to him from the side of the water marks. There is also a ladder beside her to the middle tier. The lamp that hangs at it is the first to fail after the silence, so that his lantern is the only bright point.
- **The door from zone 7 to the hall** is boarded over on the side of the hall and barred from inside. It says only «Зачинено зсередини» there, and nothing she carries opens it. From the walkway side it opens with E, slides aside with its boards and stays open. So the player cannot use it to skip zone 5.
- **Escape from zone 5.** When the water starts to rise, the player has the 40 seconds of the transition to go back to the hall or forward to the sluice hall. The farthest point is 25 metres from an exit. Both ends have rungs up to a floor above the surge level: at the hall end through a shaft and a corridor to an old opening in the end wall that is closed with thin, badly laid brickwork, and at the other end to the platform of the sluice hall. She breaks the brickwork with three blows of the wrench and drops into the hall. From the hall it is only a bricked-up arch behind a cloth. Once broken it stays open.
- **The gap in the brickwork** is 0.9 metres wide and 1.1 metres high, so the player crawls through it crouched. At the working level it is under water.
- **Doors at the middle tier.** The bell room and the upper walkway open onto the right gallery of the middle tier, 5.6 metres up, the lowest floor of the hall that is open in every water state. The door to the walkway is boarded over there.
- **The entrance tunnel** falls from 3.1 metres at its upper end to the footbridge, so its upper end stays dry in a surge. Whoever is in zones 1 or 2 then waits there until the water falls, because the grate at the end is closed.
- **The water marks** are painted in a shaft at the side of the entrance tunnel, just before the footbridge: white at the height of the surge («9.IV»), orange at the working level («СЬОГОДНІ»), blue at the level of the drought («2.VIII»), which is under water when she arrives. The orange paint is fresh. The white line of the surge also runs along the wall of the tunnel with its date, so that the height of the last great water is seen on the way.
- **The footbridge** passes a wall with an opening 2 metres high and a leaf of iron bars. The leaf slides open when the guard has heard the right mark, and stays open. A wrong answer sends her back to the marks: the guard asks again only when she has been there. In a surge the opening is under water, and this closes the footbridge.
- **The outlet.** The canal flows from the sluice through the hall into the chamber of the footbridge and leaves the station there, through a barred arch in the side wall opposite the guard, into a drain that bends away into the dark. Nobody can pass the bars. Below the entrance tunnel, which is a separate dry way, the canal ends at a wall.
- **The way out of the water in the hall.** Two long ladders at the left gallery lead from the quay past the lowest tier to the middle one.
- **Lids over the stairs** between the lowest and the middle tier shut when a surge starts. They are a floor from above, and whoever is still below can climb out through them.
- **The sluice hall** is not one open space. A low vault lies over its entrance, a wall on arches stands before the gates, and another wall runs along the platform. The platform, at 3.0 metres, holds the jammed red wheel, the handle of the bell and the stairs.
- **The way from the passage to the old rooms.** The passage comes out on the bed of the channel, before the gates. The wall of the left bank has neither steps nor rungs there. The only way up is an iron ladder at the right, onto the platform: its rungs are worn bright, a pale stone lies at its foot and a weak lamp hangs above it. From the platform she goes over the gangway beside the gates, sees the dam and the bolted door of Ostap's hut, and finds a ladder at the end of the gangway that leads down to the left bank. There the old rooms begin. So she passes the bell, the red wheel and the dam before she searches for Ostap. While the water stands at the working level somebody who swims can still climb onto the left bank.
- **The rooms beside the hall** are the old waterworks in the bank: a service passage, a machine room, a drain, a settling chamber, the room of the first keepers, a store, a passage with pipes, a room for lamps, one for valves, a tank room and a stair. The way to Ostap leads through them, about 110 metres on three floors. In the settling chamber she has to wade: three feelers wait there in drains, and three islands and a rim are out of their reach.
- **The sluice** stands at the far end of the settling chamber, which is open there up to a vault 12.8 metres high: an iron leaf 4 metres wide and 8.6 metres high in a stone frame, with the Polish inscription «ŚLUZA 1889»: the waterworks are older than the settlement, whose own painted marks are in Ukrainian. She passes it on the search for Ostap, down in the water at first. Its wheel, old and rusty, stands on a balcony 8 metres above the foot of the gate, from which she looks straight down on it. The inscription stands there once, eaten by rust, in letters 0.8 metres high and 5 metres above the working level, so that it is read from the walkway and from the wheel, also without a lamp. The way up leads through the tank room, where a board points to Dry Ford («НА СУХИЙ БРІД»). In the tunnel two rusty Polish plates point to the wheel, and the lantern beside it is seen from the junction. No sign in Ukrainian names the sluice. Three metres before the leaf, at 3.0 metres, an iron walkway crosses the chamber. The ladder out of the water stands in its middle, so whoever climbs it faces the inscription. The walkway leads along the wall into the room of the first keepers.
- **The back door** between the room of the first keepers and the porch before Ostap's hut is bolted on his side. From the porch it is a short way back to the settling chamber.
- **Ostap's hut** is built of old planks and beams onto the wall of the waterworks behind the gangway, right beside the dam, with a board roof, a stove pipe and one small window. Inside it is 2.4 by 2.9 metres, with its floor at 3.0 metres, so a surge does not reach it. It stands in the way of the water: when the hole in the dam tears further open after the choice, the water washes it away. Its door to the gangway is bolted, and the bolt does not give way to her. Ostap draws it when he sends her out to look at the dam, and from then on it stays open. The gangway leads over the channel behind the gates, with a rail on both sides there. Under it the channel has rungs of its own, which are free once the gangway has broken.
- **The gallery above the hut**, at 5.3 metres, is reached from its porch by a stair. From it one sees the lit hut below and, behind it, the dam with a lantern of its own. It lies on the way to the wheel of the old sluice, which leads from the gangway through the hut and its porch.
- **The darkness.** At the end of zone 5, in the entrance of the hall and in the rooms beside it one sees nothing without a lamp of one's own. A lantern burns at each place that matters in the last stage: in the hall at the handle of the bell and at the foot of the stairs, in the old rooms before the gate of the sluice and at its wheel on the balcony.
- **Teofila's route.** She brings food along the upper walkway, and Ostap opens the door to her knock.

## Water states

The water has three states, and each one changes the available routes. The state changes only with the story. A transition between states takes 40 seconds, so the player has time to react. All heights are measured from the working level; the deck of the footbridge and the quays are 0.3 metres above it.

| State | Level above the working one | Open | Closed | Light |
| --- | --- | --- | --- | --- |
| Drought | −1.5 m | Canal bed, entrance to zone 5 | Boat | Barely glowing |
| Working | 0 m | Market, boat, all tiers | Canal bed | Normal |
| Surge | +2.5 m | Upper walkway, the way back from zone 6 unless the old sluice has been opened | Footbridge, lowest tier, zone 5, boat, market | Bright, then fails |

The boat is moored to two posts in the canal, in the open strip between the tiers. At the working level it is a ferry: the player boards from a jetty, and it crosses to the jetty of the other quay in a few seconds. From the jetty where it is not, the player can call it. In a drought it lies on the canal bed and cannot be used. In a surge it carries nobody, but a swimmer can climb into it.

After the choice the water does not stop at the height of the surge. After the bell the whole level fills to 5.25 metres, close under the middle tier; after the silence only the sluice hall does. See [The choice](#the-choice).

Myroslava swims only on the surface and never dives, because she fears deep water. She is under water only when the water floods a passage up to its ceiling. The entrance of zone 5 is therefore closed as soon as the water covers it.

## Characters

| Character | Who they are | What they want | What they hide |
| --- | --- | --- | --- |
| Myroslava | The heroine, a storm-drain walker | To find the source of the strange surges | She fears deep water |
| Teofila | Old bell-ringer, a Counter | To preserve the surge ledger | She is going deaf and carries food to Ostap |
| Hnat Tseholka | Head of the Masons | To wall up the canal | He knows the dam will not hold |
| Yurchyk | A boy who hands out maps for nothing; somebody pays him for each, and nobody says who | To earn a place higher up | His maps are out of date as soon as the water changes, and he draws what he is told to draw |
| Sych | A loner of about fifty who sells maps in the dark | Dry matches, and to be left alone | He knows what is said about the abandoned tunnels and is afraid to say it |
| Ostap | The sluice keeper | To warn people | He is alive, though recorded as "taken by the water", and the drought is his mistake |

The guard of the footbridge has no name. He is a Mason, like the three guards behind the brickwork, but attacks nobody.

Teofila stands by the bell, Hnat on the left quay before the brickwork, Yurchyk with his board of maps at the rail of the right gallery on the middle tier. Sych sits with a crate of maps in the dark corner of the left quay beside the mouth of the tunnel, and Ostap by the stove of his room. When the water rises, Hnat climbs to the middle tier, and so does Sych, who sits down at its dark left end behind the stair; Ostap stays in his room, which is high enough, and the guard walks up the entrance tunnel.

## Residents

Besides these characters, the level has 30 residents.

- **Schedule.** Residents work, eat, trade and sleep, and a full cycle lasts 8 minutes.
- **Reactions.** When the player draws a weapon, people fall silent and back away. When the bell rings, everyone looks at the water. When the canal begins to run empty, people fall silent one after the other, go to the nearest rail in twos and threes and look down. The first time, in stage 3, they whisper about it: twelve lines, each said once. While the drought lasts the station is quieter, and now and then somebody stops at the rail. During an alarm they give each other room at narrow places and climb to the upper tiers and help those who fall behind.
- **Rumours.** There are 24 short lines that depend on the water level and on what the player has already learned.

## Story and walkthrough

The player finds out who rings the bell at night and decides whether the community will learn of it.

| Stage | Minutes | Water | What happens |
| --- | --- | --- | --- |
| 1. Entrance | 3 | Working | Myroslava follows the sound of the bell, finds the water mark and gets past the guard, who gives her the task: to find out who rings the bell at night, and why. |
| 2. Station | 8 | Working | A voice calls her from a dark corner: Sych, a strange man, sells her a map and is afraid to speak about the abandoned tunnels on it. Yurchyk gives her another one for nothing, without these tunnels. She trades, listens to rumours and sees the bell ring by itself. Teofila asks her not to look for the cause, while Hnat offers payment for the answer. The drought comes after his offer, once she has seen all of the settlement. |
| 3. Drought | 4 | Drought | The water recedes, the lamps dim, and the people at the rails whisper that it leaves. Nobody says that one can walk over the canal bed. Behind the fish cages the player finds fresh brickwork and a passage. |
| 4. Sluice | 12 | Drought | Ostap lives in the sluice hall, beyond the brickwork. He has shut off the water to keep the feelers from the people, and this was a mistake: the pressure grows, and the Masons' dam will soon fall. He pulls the bell cable to warn. Hnat walled up the passage to hide the dam. |
| 5. Great surge | 4 | Surge | The dam cracks. The player rings the bell and returns to the hall by the upper walkway, or opens the old sluice and returns by the long tunnel. |

The stages add up to 31 minutes for somebody who does not know the way. A simulated player who knows it and stops nowhere needs 13 to 17 minutes, without the introduction. Checkpoints sit at the boundaries of the five stages, and two more on the way through the sluice hall: before the water of the settling chamber and behind it.

How one stage leads to the next:

- **Introduction.** A new game opens with pictures of the station, over which Myroslava tells of the war of 2028, why people live down here and who she is. It says nothing of the river's new inhabitants and nothing of the bell: that comes with her first words in the tunnel, «Вже третю ніч б'є». She does not say the name of the place: the player hears «Сухий Брід» from the guard, with his first words. The clocks of the level begin after it.
- **The mission.** After the right answer the guard asks who she is, hears where she comes from, and gives her the task: the bell rings every night, nobody knows who rings it, and she is to find out. The talk is short, 14 lines with his question. He sends her to Teofila by the bell first and then to Hnat, who pays for an answer. Only then does the gate open. If she walks away in the middle, he begins that part again when she comes back, and until she has talked to Hnat she can ask him once more where to go.
- **Arrival.** The bell is heard 4 seconds after the start and then every 20 seconds, until the player has passed the guard. It is silent while he talks with her, because it drowns out every word, and rings again 4 seconds later at the earliest. The checkpoint behind the gate begins stage 2.
- **Sych calls.** When she comes within 7.5 metres he calls her out of the dark, and once more 3 seconds later if she has not come. He never calls while somebody speaks, while the bell rings or while she holds a weapon, and she can walk on.
- **The bell rings by itself** once, when she has stood in the bell room for 2 seconds.
- **The drought begins** 45 seconds after she has both heard Hnat's offer and been on every floor of the settlement: the quays, the lowest, the middle and the top tier, and the bell room. A floor counts after 4 seconds on it in all, also before the offer, but not while she climbs, falls or swims. It never begins earlier than 60 seconds after the offer, at the latest 10 minutes after it, and never without it. The time runs in every zone, waits for the end of a conversation and is kept in the saved game together with the floors. Nobody tells her that the water waits for this. If she has not talked to Hnat 5 minutes after the beginning of stage 2, a resident near her sends her to him, and again every 3 minutes. The checkpoint behind the brickwork begins stage 4, and so does the sluice hall for whoever gets there while the water still falls.
- **The dam cracks** before her eyes. It hums under the load of the water since stage 4 has begun, and louder once Ostap has told her about it. With his last word he sends her out to look at it, «Он, з містка видно», and draws the bolt of the door to the gangway. Out there she sees the dam beside her, and once she has looked toward it for a second, or 4 seconds after her first step onto the gangway, it breaks, but never while somebody talks. The same happens on the gallery above the hut. If she goes to neither place, it breaks all the same after about two minutes, if she is in the sluice hall. From here on the guards of the Masons do not attack any more: they run away up the stairs.
- **The end after the truth.** She leaves by the stairs and the upper walkway, and there is no way back: the dam has washed the gangway and the hut away. While she is on the walkway the water rushes up in the shaft beside her and stands close under the middle tier when she comes to its end. Behind the boarded door Hnat meets her at once with his lantern: after a few steps she stops before him. He says that she cannot go back, because the dam is washed away; that the bell has rung and the people are saved, although the water stands under the second tier; that Ostap has come out of the sluice hall, and nobody knows where he is now; and that very much water has gone on to Stari Mlyny, where nobody knows who has heard anything, because there is no connection with them any more. She says nothing, and the level ends there with the final shots, as after the silence. From the door on nothing can hurt her and nobody else speaks, and the bell falls silent before he begins.
- **Ostap calls for help.** The old sluice is open, the water has taken his hut, and Myroslava says that she has probably saved everybody. Right after that he shouts out of the flood: she is to save him, to come to him. He calls four times within about half a minute, each time more weakly, and then nothing is heard of him any more. She answers the first call, and he calls again at once, so that also whoever runs away at once hears him more than once. His voice comes from the side where the hut was, also in the long tunnel up to its end. Whoever goes to him comes to the water, and at its edge she says that it is deep and that she is afraid. When he has been silent for 3 seconds she says that nobody can be alive there any more. In the hall Hnat calls her instead, so whoever has run there by then does not say it. Nobody can save him. After a failure he is not heard again.
- **The end after the silence.** She falls through the thin brickwork into the dark, flooded hall and does not know how to get out. Hnat stands on the raised deck at the side of the water marks, shines his lantern at her and calls her: she is to swim to the light. The marks beside him are lit too, so she sees the one that the water has reached. When she is near he pulls her out by the hand, says that not everybody got away, because no bell rang, and that the water has gone on through the tunnel to Stari Mlyny, where nobody knows who will be saved, and asks what has happened and why the water came. She says nothing, and the level ends there with the final shots. From the moment she is in the hall nothing can hurt her. Whoever swims the wrong way is called back, and whoever does not find him in 100 seconds stands beside him after a short dark. Whoever climbs the long ladder beside the hole to the middle tier is called from there too, and if she comes no nearer for 10 seconds, the picture goes dark in the same way.

### The choice

When the dam cracks, the player can ring the bell and tell the truth, or silently open the old sluice. The handle of the bell is on the platform, over the gangway and beside the stairs. The wheel of the sluice is on the other side, through his hut, up to the gallery and through the tank room, and high above the sluice itself. She stands on the gangway when the dam cracks, between the two, and has time for only one of them. Ostap shouts to her what they are: «Або дзвін, або старий шлюз!» If she runs past him towards the sluice, he calls after her to hurry and where its wheel is: in the tunnel that leads to Dry Ford. The red wheel, with which Ostap has shut the gates, does not help: the pressure has jammed it long ago.

- **Ringing the bell** wakes the people, and somebody may be saved. Nobody can say beforehand whether all of them will be. Meanwhile the pressure jams the old sluice too, and all the water goes through the hall and on to Stari Mlyny.
- **Opening the old sluice** may lead the water away before it reaches the people. Ostap thinks of it only after the bell and with doubt: nobody has opened it for a hundred years, it may not even work, and he does not know whether it takes all the water. If it does not, nobody in the hall has been warned. She opens it alone.

**Why the water went away.** Ostap tells her before he speaks of the dam. A great number of feelers got into the sluice hall and swam towards the people. He saw one way to save the collector: he shut all gates with the red wheel, because without water they cannot swim. But the river went nowhere, the wheel is jammed since then, and the water stands behind the Masons' dam and presses harder every night. He calls it his mistake.

The cable of the bell and the red wheel stand on the same side of the channel as the stairs. Ostap's hut is on the far side, and so are the sluice and its wheel. A narrow gangway beside the gates leads from its door to the platform, 3 metres up, and the bell cable runs along it. After either choice the hole in the dam tears further open and takes the gangway, the hut and the cable, which is made fast at the hut. After the bell the gangway goes at once, half a second after the pull, so that nobody runs back over it to the sluice. The hut and the cable go 12.5 seconds after the bell, when Ostap has left by the back door. After the old sluice has opened all of it goes together after 2.4 seconds, while he is still in the hut. After the bell the player leaves by the stairs, after the sluice only the long tunnel is left.

**The walkway comes down.** The old sluice shakes the waterworks when it opens. In the pause before the dam tears, the vault over the end of the landing between the stairs and the upper walkway comes down: earth, bricks, blocks and beams lie there from wall to wall and up into the hole in the vault. She hears it at the wheel, on the other side of the hall. From then on no way leads over the walkway, and only the long tunnel goes back to Dry Ford. Whoever goes to the stairs all the same finds the heap at their end and can come back: through the water to the gallery above the place of the hut, and past the tank into the tunnel, at every height of the flood and with her eyes above the water. Nobody is ever buried: the vault waits as long as somebody is below it. After a failure and in a loaded game the heap lies there from the beginning.

The handle of the cable hangs at the foot of the stairs. The wheel of the old sluice is turned in three jerks, about 3 seconds of holding E. What is turned stays turned. The player has about 54 seconds, while the water rises, and twice she repeats to herself what Ostap has told her about the two. Whoever does neither goes back to the checkpoint at the beginning of stage 5.

In the surge the water leaves the sluice hall through an overflow near the dam, whose lip is at 2.3 metres. Once the level stands, the jet of the dam is thin, about as much as leaves there. That is why the level stays where it is while the dam still leaks.

After either choice the sluice hall fills further: to 3.0 metres, the floor of the platform, after about 25 seconds, and to 5.25 metres after 60. The landing of the stairs at 5.6 metres and the balcony and the tunnel at 6.2 stay dry. After the silence the water stays at 2.5 metres everywhere else, because the old sluice takes the rest. After the bell the whole level fills with the sluice hall, and nobody who is quick comes too early to see it: as soon as she is on the upper walkway, the water rises by 0.7 metres a second until it stands at 5.25 metres. After the bell she comes back to the landing after a failure or in a loaded game, and returns to the hall through the boarded door, whose bolt is on her side. After the sluice she comes back to the beginning of the tunnel, and returns through the bricked-up opening.

| Ending | What happens | What the hall shows afterwards |
| --- | --- | --- |
| Truth | The bell wakes the people and all of them climb up, but the lowest tier is lost, and very much water goes on to Stari Mlyny. Nobody knows who has been saved there, or where Ostap is. | The water stands close under the middle tier, on which the residents of the lowest crowd. Its chains hang empty. Hnat meets her at the door with his lantern. |
| Silence | The tier survives, but not everybody gets away, because no bell has rung. The water takes Ostap with his hut, and Hnat keeps his power. | The hall is dark and flooded. Hnat stands with his lantern at the water marks and pulls her out. |

After the truth the bell rings twice, and then its cable goes with the hut. Ostap leaves his hut by the back door with his lantern, before the water washes it away. He goes over the gallery above it toward the long tunnel and is not seen again: whoever follows him sees him walk into the dark, and nobody meets him in the hall. Hnat keeps his lantern and his office. The lowest tier breaks away 2 seconds after the surge has reached its height, or at once when the water rushes up, and nobody speaks of it before. After the silence the surge takes the same course as any other. Ostap is dead: the water has washed his hut away with him in it. At the wheel she hears only how the dam tears. She says that the sluice did open after all, and that she has probably saved everybody. Then he calls for help, and she does not get to him. That his hut is gone, and he with it, is told over the last shots.

The final shots show what the choice has changed, and Myroslava tells over them how it has ended. First comes the hall: after the truth with the water close under the boards of the middle tier, on which everybody stands, after the silence dark, as she dropped into it, with the water close under the boards of the lowest tier. The camera sinks from the people on the middle tier to just above the water.

- **After the truth** the second shot shows where the water has gone: through the chamber of the footbridge into the barred arch and on into the dark drain, toward Stari Mlyny. She says that here everybody lives, and that all the water has gone to her home: strangers she has woken, and her own people not. The last shot is the wall with the children's marks. The highest old line comes out of the falling water, the camera goes back and up, and the new line is drawn at 5.25 metres, 2.75 metres above it, as high as the water stood. Her last words are that she will go to Stari Mlyny as soon as the water has fallen, because somebody must have heard.
- **After the silence** the water has fallen again behind the next shots. They show the dark water of the sluice hall where the hut of Ostap stood, with broken beams in the wall and boards and his hat on the water, and then Hnat with his lantern on the quay, first from afar and then near. Over these shots she says that Ostap called and she did not reach him, and why she told Hnat nothing: she is to blame, because she did not ring the bell, but without the sluice all would have died, and Hnat is a lying monster anyway. Her last words are that the water has gone on to Stari Mlyny, where she comes from. The new water line on the wall is level with the highest old one.

## Mechanics

Every mechanic rests on water: it controls routes, light, sound and combat.

- **Water.** The state changes only with the story. The three gates are shut, and the one red wheel that moves them is jammed. A transition takes 40 seconds.
- **Movement.** Myroslava walks, runs, crouches, wades, swims on the surface and climbs rungs. She climbs out of the water by swimming against a low edge.
- **Light.** The player's lamp holds 4 minutes of charge and can be recharged by hand crank. Cranking is audible at 8 metres. The station's lamps run on the water wheel and follow the water state. The guard's lantern at the footbridge burns oil and is always the same.
- **Sound.** A footstep is heard at 4 metres, running at 10 and moving through water at 14. The bell drowns out everything for 6 seconds.
- **Bell rhythm.** During stages 3 and 4 Ostap rings at a fixed interval, so the player can learn it and move past feelers under the sound. While she is beside him the bell is silent, because it is he who pulls the cable.
- **Damp.** After a dunking the harpoon gun misfires one shot in four until it is dried by a stove. There are two stoves: one in the main hall and one in Ostap's hut.

### Weapons

- **Pneumatic harpoon gun.** Holds one shot and takes 2 seconds to reload. Myroslava has the gun with 5 harpoons from the start, and 18 more lie in 12 places on the level, in some of them two or three together. A harpoon that has struck a wall, the floor or wood stays there until she pulls it out; one that has flown as far as it can, or that water has stopped, lies on the ground. One that has hit an enemy is lost. After a failure she never has fewer than at the last checkpoint. Where a harpoon strikes, it is heard: 12 metres on stone, wood and water, 18 on iron. This noise comes after that of the shot, so feelers go there.
- **Adjustable wrench.** Serves for close combat and breaks the thin brickwork behind zone 5.

In zones 5 and 7 she can shoot out the lamps, except those that keep glowing in every water state. A checkpoint restores a lamp broken after it. Three loads hang on ropes from the vault, over the first feeler pool of the walled-up passage, over the pool of the sluice hall and over the way of a guard there. A harpoon brings one down: it kills a feeler, sends off a guard, costs the player one hit, and is heard for 20 metres.

### Enemies

| Enemy | Count | How it finds the player | Weakness |
| --- | --- | --- | --- |
| Feeler, a blind creature with long whiskers | 11 | By sound and ripples | Loses the trail when the bell rings |
| Mason guard | 3 | By light and movement | Retreats once wounded |

In the drought the feelers live in the deep pools left in zones 5 and 6 and in the drains beside them. The pools are 1.1 metres deep then, and the player has to wade through their water. The first feeler rises 3.6 metres from her and only shows itself for up to 4 seconds: a noise of hers after the first moment, or stepping into its reach, ends that at once. Until then the others in the passage lie unseen and hear nothing.

A feeler that hunts her also comes out of the water: it throws itself ashore and crawls after her for up to 6 seconds and 8 metres, onto ground up to 0.2 metres above its water, and then goes back; if she stands in its way it strikes. Never do two come ashore after her within 8 metres of each other. At most two feelers hunt her at once in the passage, three in the sluice hall and one in high water. Wading crouched, which is heard at 4 metres instead of 14, waiting for the bell and reaching an island keep her safe, and whoever runs through the ford can get through without a hit.

A guard retreats after one hit. A feeler dies after two. Each enemy hit costs the player one of their three.

Two feelers live in each of the two pools of zone 5, one in a drain at the ford between them, three in the old pool of zone 6 and three in drains of its settling chamber. One guard walks through the machine rooms beside the hall, one along the dry way to the gates, one on the platform. When the water rises, the first two climb to the floors above it. Besides, a swarm of small feelers fills the pool of the hall: they do no harm themselves, but whoever stands among them is heard by the others. Guards hunt the player in zones 5 and 6 only and do not follow over rungs.

Each enemy moves through four behaviour states:

1. **Idle.** Walks its route.
2. **Search.** Goes to the last known position and searches for 12 seconds.
3. **Attack.** Pursues the player until it loses them for 5 seconds.
4. **Retreat.** A guard falls back once wounded, and a feeler swims away from the bell.

Between the first notice and an attack at least one second passes, and a raised arm or raised whiskers announce each blow. A blow also begins when the player will be within reach by the time it falls, so running past an attacking enemy costs a hit, and stopping or stepping back in time does not. The player cannot walk through an enemy, but can squeeze past it along a wall. Whoever stands more than 0.4 metres above the water is out of reach of a feeler. A hit throws a feeler back 1 metre, it stays away for 5 seconds, and the others are careful for 4. One that has caught her clings to her and bites after 2 seconds; a hit, the bell, running or reaching an island makes it let go. Guards see but do not hear. In the darkness of a lamp that she has shot out a guard sees her only from 2.5 metres, unless her own lamp is on.

### Combat rules

- Every fight can be avoided.
- In the station weapons do not fire; they only change how people behave. Outside of it she keeps them lowered while one of the people she can talk to, such as Ostap, stands before them. Before a hole in the thin brickwork she keeps the gun lowered as well, because it points into the station.

### Failure

The player survives three hits or 20 seconds under water, then returns to the last checkpoint. Reaching a new checkpoint and returning to the last one after a failure restore all hits; there is no other healing.

### Trade

The currency is dry matches in sealed tubes. The player brings five matches along, enough for one map, and finds more on the level. Five tubes with two matches each lie in zones 1 to 4, away from the straight way; the one under the footbridge is dry only in a drought. A failure takes nothing away. Trade in this version is limited to two goods:

- **Maps** cost three matches from Sych's crate. From the board beside Yurchyk they cost nothing. She keeps one of each, each for the water in which she got it, and neither replaces the other. Sych sells nothing in a surge and after the choice. A map shows every floor for itself, with what stands there, the ladders and stairs, the boat, and the ways that are open in the water state for which it was drawn. It does not change with the water or with where she has been, so an out-of-date map shows a route that the current water state has closed. Sych's map shows the abandoned tunnels behind the boarded door, as far as he knows them: without the sluice, the way over the canal bed and the room of the keeper. Yurchyk's map shows only earth there. Whoever has Sych's map knows about these tunnels and can ask people about them. When she has both and looks at the newer one, she says to herself, once, that they differ (`maps_differ`).
- **An oiled rag** from the resident behind one of the market stalls, which dries the harpoon gun once without a stove. This resident sells whenever they are awake and at their place, also during a meal, and in a surge on the middle tier.

The other market stalls are scenery.

## Voice-over content

Every line on the level is voiced twice, in Ukrainian and in English: the conversations of Myroslava, Teofila, Hnat, Yurchyk and Ostap, of the guard at the footbridge and of Sych, 24 resident rumours, 12 whispers for the moment in which the water runs away, one call that sends her to Hnat, what the seller of the rags says, a quarrel at the fish cages, and 67 lines that Myroslava says to herself. Each of the five characters, Myroslava included, has their own voice, and so have the guard and Sych; the rumours are shared among four resident voices. That makes eleven voices.

**How people speak.** Nobody speaks like a book. Everybody has a manner of their own, in the words and in the voice, and people laugh, sigh, cough, stammer and lose their temper:

| Who | Manner |
| --- | --- |
| Myroslava | In her early twenties, haughty, sarcastic and quick: thinks she is cleverer than everybody, answers back, swears ("чорт", "зараза", "трясця"). Half sentences, no book words. Only in the introduction she is somebody else: alone with her thoughts, she speaks slowly, low and sadly, without a joke. The ending she tells as to a friend. When it is about the water or her family, the jokes stop |
| Teofila | Loud and tender, "дитинко", "йой"; hears half and answers something else |
| Hnat | A pompous official, "за порядком", "не передбачено", until his anger breaks through |
| Yurchyk | Fast and cheeky, swears "бігме", laughs at his own jokes |
| Ostap | Has not spoken to anybody for long: searches for words, repeats them, breaks off |
| The guard | Lazy and grumbling, swallows half of the sentence |
| Sych | Whispers, speaks of himself by his name, repeats words, sniffs and giggles |
| Resident 1 | A market woman, shrill, indignant about everything |
| Resident 2 | A sly trader, "шановна", "між нами" |
| Resident 3 | A grumbling old man, "ге", "тьху", "холера" |
| Resident 4 | A frightened girl, breathless, giggles from nerves |

In Ukrainian they are all native speakers without a foreign accent; the difference lies in the words, the pace and the temper. In English the same voices speak as native speakers would put it, with colloquial words. Myroslava, Hnat, Ostap, Teofila and the guard of the footbridge have the long conversations and speak without an accent, in every line. Yurchyk, Sych and the four residents have a Ukrainian accent that can be heard in every line and is easy to understand. The introduction and Myroslava's last monologue are in correct English: there she tells her story to the player, and not to the people of the station. The manners stay, told with English means: Teofila says "dearie" and "yoi", Hnat "in accordance with procedure", Yurchyk "cross my heart", the old man "bah". The names and words of the English texts, and the manner of everybody in them, are in [the glossary of Phase 6](../phases/phase-6/glossary.md).

**What she says to herself.** Myroslava comments on what happens to her: a map held upside down, a missed shot, a bite, a stove, a guard who runs away. On the way in, in the hall and while she waits, several such lines follow each other. She does not speak over anybody, over the bell or when an enemy is about to strike, does not say the same again before all lines for a moment have been heard, and never tells where to go. What happens again and again she comments on only every third time. What she reads on the gate of the sluice, on the wall of the long tunnel and at its end she remarks on without the usual pause between two remarks. The inscription on the sluice she reads from the walkway before it, once in a game, in five lines that belong together. After the silence she says that it is deep and that she is afraid as soon as she stands at the edge of the flood in the sluice hall, and later whenever she goes into deep water there. From the talk with Ostap on she makes no jokes, except in pain and at the wall that closes the way back. Once she quarrels with a woman who tends the fish cages; the player can walk away.

**What everybody hides.** All know that something goes on behind the hall, and nobody tells her. On Sych's map it is «Закинуті тунелі», and on Yurchyk's it is missing. Who has Sych's map can ask the guard, Teofila, Hnat and Sych about it, and Yurchyk once she has noticed that the maps differ, each once, and each evades it in their own way; four rumours are about it too. The word «шлюз» is said by nobody before Ostap, except by Myroslava herself once she stands in front of it.

**What nobody says.** No line tells the player that one can walk over the bed of the canal, that there is a door to the upper walkway or a way to the sluice hall, or that the masonry at the end of the long tunnel can be broken. People wonder aloud where the water has gone. The rest she finds herself. Only Yurchyk and a rumour speak of the fresh bricks behind the fish cages.

## Balance values

Every number in this document's mechanics lives in `data/balance.tres`, so balance can change without touching code. This table is the list of that file's fields.

| Field | Value | Meaning |
| --- | --- | --- |
| `water_level_drought_m` | −1.5 | Water height in drought, relative to the working level |
| `water_level_working_m` | 0.0 | Water height in the working state |
| `water_level_surge_m` | 2.5 | Water height in the surge |
| `water_transition_s` | 40 | Duration of a transition between states |
| `lowest_tier_lift_m` | 0.7 | How far the lowest tier rises in a surge |
| `lowest_tier_lift_s` | 15 | How long that takes |
| `lowest_tier_clearance_m` | 0.3 | How far the falling water must be below the beams of the resting tier before the tier comes down |
| `ferry_crossing_s` | 7 | How long the boat takes from one jetty to the other |
| `dam_jet_left` | 0.08 | What is left of the thickness of the jet of the dam once the level stands at the surge: about as much water as leaves through the overflow |
| `dam_tears_after_truth_s` | 0.5 | So long after the bell the hole in the dam tears further open and takes the gangway with it, before she can run back over it |
| `hut_goes_after_truth_s` | 12.5 | So long after the bell the water takes the hut of Ostap and the cable of the bell. He has left by the back door by then |
| `dam_tears_after_silence_s` | 2.4 | The same after the old sluice has been opened |
| `walkway_falls_after_silence_s` | 0.4 | So long after the old sluice has been opened the vault before the upper walkway comes down. It lies on the floor before the dam tears |
| `sluice_flood_deck_m` | 3 | After the choice the sluice hall fills further, and after the bell the whole level with it. First the water reaches this height: the floor of the platform and of Ostap's hut |
| `sluice_flood_deck_s` | 25 | So long after the choice it stands there. After a very early choice it is some seconds later, because the passage lets the water out until it is full |
| `sluice_flood_full_m` | 5.25 | The last height of this flood, below the landing of the stairs at 5.6 m |
| `sluice_flood_full_s` | 60 | So long after the choice it stands there, and stays for good |
| `sluice_flood_m_s` | 0.25 | It rises no faster than this when it is late |
| `flood_rush_m_s` | 0.7 | After the bell it rises so fast from the moment she is on the upper walkway, so that it stands when she opens the door to the hall |
| `flood_over_deck_from_s` | 9.5 | But so fast only as far as it comes over the floor of Ostap's hut no earlier than so long after the bell: he needs the time to get out |
| `door_open_s` | 1.5 | How long the door of the upper walkway, the gate of the footbridge and the back door of the porch take to open |
| `keeper_door_waits_s` | 1.5 | Ostap draws the bolt of the door to the gangway so long after his last word about the dam, with which he sends her out to look at it |
| `brickwork_blows` | 3 | Blows with the wrench that break the thin brickwork at the end of the corridor behind zone 5 |
| `walk_speed_m_s` | 2.2 | Walking, metres per second |
| `run_speed_m_s` | 4.4 | Running |
| `crouch_speed_m_s` | 1.2 | Walking crouched |
| `wade_speed_m_s` | 1.4 | Wading in deep water |
| `swim_speed_m_s` | 1.5 | Swimming |
| `climb_speed_m_s` | 1.5 | Climbing rungs |
| `stand_height_m` | 1.7 | Height of the heroine |
| `crouch_height_m` | 1.0 | Her height when crouched |
| `body_radius_m` | 0.3 | Half her width |
| `steepest_slope_deg` | 45 | The steepest ground she walks on, degrees |
| `step_height_m` | 0.35 | The highest step she walks over |
| `climb_out_m` | 0.45 | The highest edge above the water she climbs out over |
| `wade_from_m` | 0.25 | Depth from which she wades |
| `swim_from_m` | 1.2 | Depth from which she swims |
| `walk_acceleration_m_s2` | 18 | How fast she comes to her speed on the ground, metres per second in a second |
| `swim_acceleration_m_s2` | 6 | The same in the water |
| `fall_acceleration_m_s2` | 4 | The same in the air, where she can hardly change her way |
| `swim_eyes_m` | 0.15 | How far a swimmer's eyes are above the water |
| `float_speed_m_s` | 1.5 | How fast she floats up to the surface |
| `water_drag` | 10 | How strongly water slows a fall |
| `climb_out_s` | 0.6 | How long climbing out of the water takes |
| `step_off_rungs_s` | 0.4 | How long stepping off the top of the rungs takes |
| `crouch_tap_s` | 0.3 | The longest press of the crouch key that keeps her crouched |
| `reach_m` | 2 | How far away a thing can be used |
| `lamp_charge_s` | 240 | Full lamp charge |
| `crank_recharge_rate` | 8 | Seconds of light gained per second of cranking |
| `crank_noises_per_s` | 2 | How often cranking can be heard, times per second |
| `lamp_start_charge_s` | 45 | Charge at the start of the level, so that it runs low in the tunnel |
| `lamp_dims_below_s` | 40 | Charge below which the light gets weaker and flickers |
| `surge_bright_s` | 8 | How long the station lamps burn bright once the water stands at the surge level |
| `surge_failing_s` | 7 | The time over which they then go out, one after another |
| `crank_noise_radius_m` | 8 | How far cranking is heard |
| `step_noise_radius_m` | 4 | How far a footstep is heard |
| `run_noise_radius_m` | 10 | How far running is heard |
| `wade_noise_radius_m` | 14 | How far moving through water is heard |
| `crouch_noise_radius_m` | 1.5 | How far a footstep is heard when she walks crouched |
| `crouch_wade_noise_radius_m` | 4 | How far wading is heard when she wades crouched |
| `shot_noise_radius_m` | 10 | How far a shot is heard |
| `harpoon_strike_noise_radius_m` | 12 | How far a harpoon is heard where it strikes stone, wood or water |
| `harpoon_iron_noise_radius_m` | 18 | The same where it strikes iron |
| `load_noise_radius_m` | 20 | How far a hanging load is heard when it comes down |
| `step_length_m` | 0.75 | Way between two footsteps, walking |
| `run_step_length_m` | 1.2 | The same, running |
| `rung_step_length_m` | 0.5 | The same on rungs |
| `loud_drop_m` | 0.5 | A fall from this height on is as loud as running |
| `bell_mask_s` | 6 | How long the bell drowns out all other sound |
| `bell_interval_s` | 45 | Time between Ostap's rings in stages 3 and 4 |
| `damp_misfire_chance` | 0.25 | Misfire chance of a wet harpoon gun |
| `harpoon_capacity` | 1 | Shots per load |
| `harpoon_reload_s` | 2 | Reload time |
| `stove_relight_s` | 20 | How long after a flood a stove is lit again |
| `harpoon_start_count` | 5 | Harpoons she has at the start, one of them in the gun |
| `harpoon_speed_m_s` | 40 | Speed of a harpoon |
| `harpoon_range_m` | 25 | How far a harpoon flies |
| `harpoon_water_drag` | 10 | How strongly water slows a harpoon; with 10 it flies about 4 metres in it |
| `harpoon_stops_at_m_s` | 2 | Speed at which water has stopped it |
| `misfire_pause_s` | 0.5 | Time after a misfire before the next try |
| `gun_draw_s` | 0.35 | Time to take out the gun |
| `gun_return_s` | 0.3 | Time after swimming or climbing before the gun is back in her hands |
| `wrench_reach_m` | 1.7 | How far a blow with the wrench reaches |
| `wrench_side_m` | 0.25 | How far beside the middle of the view it still strikes somebody |
| `wrench_swing_s` | 0.8 | How long a blow with the wrench takes |
| `wrench_windup_s` | 0.27 | Time from the beginning of the blow until it falls |
| `player_max_hits` | 3 | The hit that sends the player back to the checkpoint |
| `guard_hits_to_retreat` | 1 | Hits after which a guard retreats |
| `feeler_hits_to_die` | 2 | Hits that kill a feeler |
| `load_hits` | 2 | How many hits a falling load is for an enemy under it; for the player it is one |
| `load_strikes_within_m` | 0.6 | Whoever is nearer than this to the middle of the falling load is struck |
| `load_water_drag` | 4 | How strongly water slows a falling load |
| `lamp_glass_m` | 0.44 | A harpoon that passes the middle of the glass of a lamp within half of this breaks it |
| `air_s` | 20 | Time the player survives under water |
| `hit_pause_s` | 1 | Time after a hit in which another one does not count |
| `air_recovery_s` | 3 | Time above water after which her air is full again |
| `enemy_sense_hz` | 10 | Sense checks per second |
| `enemy_search_s` | 12 | Search duration |
| `enemy_lose_s` | 5 | Time out of contact before an attack ends |
| `enemy_search_around_m` | 2 | How far around the last known place an enemy searches |
| `enemy_look_min_s` | 0.5 | Shortest stop at a place while searching |
| `enemy_look_max_s` | 1.5 | Longest stop at a place while searching |
| `enemy_notice_s` | 1 | Time after the first notice before an enemy can attack |
| `enemy_windup_s` | 0.7 | Time from the raised arm to the blow |
| `enemy_recover_s` | 1.5 | Time an enemy stands after a blow |
| `guard_walk_m_s` | 1.2 | Speed of a guard on the route |
| `guard_search_m_s` | 1.8 | The same, searching |
| `guard_run_m_s` | 3.4 | The same, attacking and retreating |
| `guard_reach_m` | 1.4 | How far the blow of a guard reaches |
| `guard_reach_up_m` | 1.2 | How far above or below him it still reaches |
| `guard_spare_reach_m` | 0.1 | How much nearer than that he begins the blow |
| `guard_view_deg` | 120 | Width of the view of a guard, degrees |
| `guard_view_up_down_deg` | 60 | How far up and down he sees, degrees |
| `guard_sees_lamp_m` | 18 | How far a guard sees the player with her lamp on |
| `guard_sees_walking_m` | 9 | The same without the lamp, while she walks or runs |
| `guard_sees_crouching_m` | 5 | The same, while she moves crouched |
| `guard_sees_still_m` | 2.5 | The same, while she keeps still |
| `guard_sees_in_dark_m` | 2.5 | The most that he sees of her without the lamp in the darkness of a lamp that she has shot out, however she moves |
| `dark_missing_light` | 0.04 | So much light has to be missing from the lamps that she has shot out before a place counts as dark. A white lamp of energy 1 gives 1 at a distance of 1 metre |
| `guard_still_m_s` | 0.2 | Below this speed the player keeps still |
| `guard_look_deg` | 100 | How far he turns his head to both sides while searching and attacking, degrees |
| `guard_look_s` | 2.8 | Time for one turn of the head to and fro |
| `guard_turn_deg_s` | 70 | How fast he turns round where he can go no farther, degrees per second |
| `guard_apart_m` | 0.65 | Distance that a guard keeps from her and from another hunting guard |
| `feeler_swim_m_s` | 0.7 | Speed of a feeler on its route |
| `feeler_search_m_s` | 2 | The same, searching |
| `feeler_chase_m_s` | 3.2 | The same, attacking and retreating |
| `feeler_reach_m` | 1.4 | How far a feeler strikes out of the water |
| `feeler_reach_up_m` | 0.4 | Whoever stands higher above the water is out of its reach |
| `feeler_depth_m` | 0.4 | The least depth of water in which a feeler swims |
| `feeler_flee_s` | 5 | Time a wounded feeler stays away |
| `feeler_apart_m` | 1.2 | Distance that two hunting feelers keep |
| `feelers_hunt_in_passage` | 2 | So many feelers at most hunt her at the same time in the walled-up passage |
| `feelers_hunt_in_sluice` | 3 | The same in the sluice hall |
| `feelers_in_level` | 11 | So many hunting feelers live in the level at most |
| `feeler_hold_s` | 2 | After a blow in the water a feeler clings to her for so long, and then it bites |
| `feeler_hears_share` | 1.25 | How much farther than the numbers above a feeler hears her, except crouched steps |
| `feeler_leap_m` | 0.9 | How far a feeler throws its body at her in a blow |
| `feeler_leap_s` | 0.25 | How long this leap takes |
| `feeler_spare_reach_m` | 0.4 | How much nearer than leap and reach together it begins the blow |
| `feeler_blow_side_m` | 0.6 | How far beside the line of the leap somebody is still struck |
| `feeler_aim_ends_s` | 0.2 | It holds the line of its leap from so long before the leap on |
| `feeler_surge_reach_up_m` | 0.6 | The same as `feeler_reach_up_m` in a surge, when it rises over the edge of the platform |
| `feeler_strikes_apart_s` | 1.2 | Least time between the blows of two feelers |
| `feeler_careful_s` | 4 | When a feeler is hurt, the others keep away from her for so long |
| `feeler_careful_m` | 15 | The others hear from this far that one is hurt |
| `feeler_thrown_back_m` | 1 | How far a hit throws a feeler back |
| `feeler_burst_m_s` | 5 | Speed at which a feeler throws itself out of the water |
| `feeler_burst_s` | 0.35 | How long it does so |
| `feeler_crawl_m_s` | 3 | Speed of a feeler that crawls over the bed |
| `feeler_crawl_s` | 6 | After this time out of the water it turns back |
| `feeler_crawl_m` | 8 | It gets no farther from the place where it left the water |
| `feeler_crawl_up_m` | 0.2 | The highest ground above the water that it crawls on |
| `feeler_rest_s` | 8 | So long it stays in the water before it comes out again |
| `feeler_ambush_m` | 3.6 | The feeler from the drain rears up when she is this near. Until then the others in the passage hear nothing |
| `feeler_ambush_s` | 4 | At first it only shows itself, for so long |
| `feeler_ambush_deaf_s` | 1.5 | At the beginning of this it does not hear her |
| `crowd_cycle_s` | 480 | Length of the residents' daily cycle |
| `resident_slowest_m_s` | 0.7 | Speed of the slowest resident |
| `resident_fastest_m_s` | 1.4 | Speed of the fastest resident |
| `resident_hurry_m_s` | 2.2 | Speed of the residents in an alarm |
| `resident_climb_m_s` | 0.6 | How fast people climb a ladder |
| `resident_hurry_climb_m_s` | 1.2 | How fast they climb it in an alarm |
| `resident_stair_share` | 0.75 | Speed on steep stairs, as a share of the walking speed |
| `resident_fastest_stair_m_s` | 1.4 | Nobody goes faster than this on stairs |
| `resident_climb_apart_m` | 1.75 | How far two people who climb one behind the other keep apart |
| `resident_hurry_climb_apart_m` | 1.3 | The same in an alarm |
| `crowd_notices_within_s` | 0.25 | Residents turn to a weapon or to the bell within this time |
| `fall_seen_m` | 14 | Within this distance residents look up when bricks fall out of a wall |
| `fall_watched_s` | 4 | For how long they look there |
| `hush_radius_m` | 8 | How near a drawn weapon residents fall silent and back away |
| `hush_keeps_m` | 4 | How far from the weapon they stop |
| `hush_steps_back_m` | 0.5 | Everybody who can backs away at least this far |
| `hush_lasts_s` | 4 | Time after the weapon is gone until they go back to their routine |
| `alarm_helpers` | 3 | How many residents help somebody who falls behind in an alarm |
| `rumour_radius_m` | 5 | How near to the player a resident tells a rumour |
| `rumour_shortest_pause_s` | 12 | Shortest pause between two rumours |
| `rumour_longest_pause_s` | 25 | Longest pause between two rumours |
| `water_draws_from_m` | 5 | When the water runs away, residents go to a rail or an edge that is this near |
| `whisper_first_s` | 2.5 | The first whisper about it comes so long after the beginning |
| `whisper_radius_m` | 12 | How near to the player somebody whispers |
| `whisper_pause_s` | 1.1 | Pause between two of the first and of the last whispers |
| `whisper_overlap_s` | 1.5 | In the middle the next whisper begins so long before the end of the one before |
| `whisper_holds_s` | 12 | What is whispered about running water is said until so long after it has come to a stand |
| `talk_ends_at_m` | 5 | Distance at which a conversation ends because the player has gone away |
| `voice_heard_m` | 25 | How far a conversation is heard and has subtitles |
| `rumour_heard_m` | 14 | The same for a rumour |
| `guard_greets_at_m` | 3 | Distance at which the guard of the footbridge speaks first |
| `water_marks_seen_at_m` | 3 | After a wrong answer the guard asks again when she has been this near to the water marks |
| `sych_calls_at_m` | 7.5 | Distance at which Sych calls her when she comes near for the first time |
| `sych_calls_again_after_s` | 3 | He calls once more so long after that if she has not come to him |
| `sych_calls_again_at_m` | 18 | The second call comes only while she is not farther away than this |
| `sign_read_at_letters` | 30 | In another language than Ukrainian: a sign is read from so many heights of its letters away |
| `sign_read_aside_deg` | 70 | and from so far to the side of the straight view |
| `sign_looked_at_deg` | 10 | and when she looks past it by no more than this |
| `sign_read_light` | 0.005 | So much light from lamps has to fall on it; a white lamp of energy 1 gives 1 at 1 metre |
| `matches_at_start` | 5 | Matches that she has at the beginning of a new game |
| `matches_in_tube` | 2 | Matches in one tube |
| `map_price_matches` | 3 | Price of a map from Sych, in matches. Yurchyk's cost nothing |
| `rag_price_matches` | 4 | Price of an oiled rag, in matches |
| `arrival_bell_first_s` | 4 | Time from the start of the level to the first ring of the bell |
| `arrival_bell_every_s` | 20 | Time between the rings until she has passed the guard |
| `bell_alone_after_s` | 2 | In stage 2 the bell rings by itself when she has been in its room for so long |
| `floor_counts_after_s` | 4 | A floor of the main hall, or the bell room, counts as visited when she has stood or walked on it for so long in all |
| `drought_after_floors_s` | 45 | The drought begins so long after she has both heard Hnat's offer and visited all of these floors |
| `drought_earliest_s` | 60 | It never begins earlier than this after the offer |
| `drought_latest_s` | 600 | It begins at the latest so long after the offer, whatever she has visited. Without the offer it never begins |
| `summons_first_s` | 300 | If she has not talked to Hnat so long after the beginning of stage 2, a resident sends her to him |
| `summons_again_s` | 180 | Pause until a resident sends her to him again |
| `dam_cracks_seen_s` | 1 | Ostap has sent her out to look at the dam. On the gangway, or on the gallery above his hut, it cracks once she has looked toward it for so long |
| `dam_cracks_out_there_s` | 4 | At the latest it cracks so long after her first step there, wherever she looks and also if she goes farther |
| `dam_cracks_latest_s` | 120 | If she goes to neither place it cracks so long after she has heard of the danger, as soon as she is in the sluice hall and it is quiet |
| `dam_cracks_after_s` | 3 | So long nobody may have talked before it cracks in that last case |
| `choice_time_s` | 54 | Time for the choice, from the crack on |
| `old_wheel_turn_s` | 3 | So long E is held at the wheel of the old sluice until its leaf is up, in three jerks. What is turned stays turned, and whoever has begun in time can finish |
| `hurry_first_s` | 20 | When she repeats for the first time what he has told her, counted from the crack |
| `hurry_second_s` | 38 | When she does so for the second time |
| `truth_rings` | 2 | How often the bell rings, one ring after another, when she has pulled the cable. Then the cable goes with the hut |
| `truth_ring_pause_s` | 5 | Quiet after each of these rings before the next one, so that people can be understood |
| `ostap_leaves_after_s` | 8 | So long after the truth Ostap leaves his hut if he has not said anything before |
| `ostap_leaves_m_s` | 2.1 | How fast he walks then. He is on the stairs before the water of the sluice hall is over the platform |
| `tier_breaks_after_s` | 2 | The lowest tier breaks away so long after the surge has reached its height |
| `ostap_calls_pause_s` | 2.2 | After the silence Ostap calls for help again so long after the last word |
| `ostap_calls_louder_db` | 10 | So much louder than people speak he calls the first time |
| `ostap_given_up_after_s` | 3 | So long after his last call she says that nobody can be alive there |
| `rescue_reach_m` | 2.2 | Hnat takes her out of the water when she is so near to the place before him, and she stops before him when she is so near on foot |
| `rescue_call_pause_s` | 3 | He calls her again so long after his last word |
| `rescue_call_louder_db` | 10 | So much louder than people speak he calls |
| `rescue_astray_m` | 2 | He calls her back when she is so much farther from him than she has been |
| `rescue_latest_s` | 100 | If she has not come to him so long after she has come into the hall, she stands beside him after a short dark |
| `rescue_from_above_s` | 10 | The same if she is on the middle tier or higher and comes no nearer to him for so long. After the truth, if she is in the hall for so long and not before him |
| `rescue_silence_s` | 1.5 | He has said his last word, and she says nothing for so long. Then the level ends |
| `aside_pause_s` | 25 | Shortest pause before a remark that Myroslava makes to herself, except for the inscription on the sluice, the mark in the long tunnel and the wall at its end |
| `aside_shout_pause_s` | 8 | Shortest pause between two of her short shouts, for example after a bite |
| `aside_turns_every` | 3 | What happens again and again she comments on only every so many times |
| `aside_idle_after_s` | 35 | She has a remark about it when the player has done nothing for so long |
| `aside_lamp_below_s` | 15 | Charge of the lamp, in seconds, at which she scolds it |
| `aside_bell_rings` | 5 | After so many rings she has had enough of the bell |
| `quarrel_at_fish_m` | 2.5 | The quarrel at the fish cages begins when she stands so near to a place where the cages are tended |
| `quarrel_after_s` | 1.5 | And has stood there for so long |
| `quarrel_ends_at_m` | 4 | It is broken off when she has gone this far from the resident |

The number of harpoons, feelers and guards is set by placing them in the level scenes, not in `balance.tres`.

## Open questions

None at the moment.
