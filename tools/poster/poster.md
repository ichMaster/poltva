# The poster: Myroslava in the tunnels

For an image generator. Copy a block as it is. The prompts are in English, because the generators follow it best.

The picture: we stand behind Myroslava at the mouth of a brick tunnel. Her body faces away from us, into the dark. Only her head is turned back over the shoulder, and she smiles slyly, as if she knew something that we do not.

## The picture

![Myroslava on the quay, seen from behind, her head turned back](<Темноволоса героїня в підземному тунелі.png>)

The owner made it from the prompt below with OpenAI's image generator on Dec 27, 2026, 1024 × 1536. Its content credentials (C2PA) are still in the file and say so. By [OpenAI's terms](https://openai.com/policies/terms-of-use/) the output belongs to whoever made it. Godot does not see this folder (`.gdignore`). The main menu shows a copy without the upper 26 and the lower 116 rows, `menu/poster.jpg`:

```
sips -s format jpeg -s formatOptions 92 --cropOffset 26 0 -c 1394 1024 "tools/poster/Темноволоса героїня в підземному тунелі.png" --out menu/poster.jpg
```

## Prompt

```
Cinematic video game poster, vertical. A young adult woman, 23 years old, a storm-drain walker, seen from behind, full back view, standing still at the mouth of an old brick tunnel. Her shoulders, hips and feet point straight away from the camera into the tunnel. Only her head is turned back over her right shoulder, face in three-quarter profile, eyes looking directly at the viewer, a sly crooked half-smile with one corner of the mouth raised, one eyebrow slightly up: cocky, sarcastic, amused.

She wears a worn olive canvas work jacket with a patched back, dark knitted fingerless gloves, heavy dark trousers, wet rubber boots. Dark hair in a messy low bun with loose damp strands, a smear of soot on the cheek. In her right hand, held low, a home-made harpoon gun built from a small red fire extinguisher, a steel pipe and brass fittings with a round pressure gauge, one steel harpoon loaded. On her belt a small hand-crank dynamo lamp that shines warm light on the wet stones.

Background: a huge 19th-century brick storm drain under Lviv. A high vault of dark damp brick, a black canal running down the middle into the distance, wooden platforms on heavy iron chains in three tiers, ropes with laundry, patched sailcloth curtains, a few caged amber lamps, tiny silhouettes of people far away. Further in, the tunnel sinks into complete darkness. On the black water close to her, only a few quiet rings, as if something had just moved below.

Light: warm amber lamps from the depth outline her shoulders and hair, a soft warm light from the lamp on her belt touches her cheek and smile, everything else deep shadow, thin mist over the water, reflections of the lamps on the wet stone and the canal. Colours: amber, brown brick, olive, black-green water, one accent of worn red on the harpoon gun.

Low camera at waist height, 35 mm lens, she fills two thirds of the height, slightly right of the centre. The upper quarter of the picture is dark empty vault, left free for a title. Realistic, detailed, film grain, natural skin, no text.
```

## Short prompt

For generators that take only a few hundred characters:

```
Cinematic game poster, back view of a 23-year-old woman in an olive canvas jacket and rubber boots, body facing away into a vast dark brick storm drain, only her head turned over her shoulder, sly crooked smile, looking at the viewer. Red home-made harpoon gun in her hand, glowing lamp on her belt. Black canal, wooden tiers on chains, amber lamps, mist, rings on the water. Realistic, dark, empty space at the top, no text
```

## What must not be in the picture

```
text, letters, logo, watermark, turned torso, front view, wide toothy grin, sword, modern rifle, gas mask, neon, cyberpunk, sky, daylight, plants, trees, tentacles, monster, extra fingers, extra limbs, revealing clothes, anime, cartoon
```

## Format

| Use | Size | Change in the prompt |
| --- | --- | --- |
| Poster | 2:3, at least 2000 × 3000 | None |
| Wide picture | 16:9, at least 2560 × 1440 | "horizontal" instead of "vertical"; she stands at the right third, and the left half is free for the title |

## What a good picture has

1. The back is seen fully. If the shoulders are turned too, add: `strict back view, torso not rotated, only the neck is turned`.
2. The smile is small and crooked. If it is too friendly, add: `smirk, lips closed`.
3. The eyes look at the viewer, and both hands have five fingers.
4. The harpoon gun is red and home-made and does not look like a rifle.
5. The water is black, with rings only. What lives in it is not shown: the player is to be surprised by it.
6. No letters. The title is set afterwards.

## The title

Set it by hand over the dark vault, because generators misspell Ukrainian words:

```
ПОЛТВА
```

A line below it, if there is to be one:

```
Тихо. Вона слухає.
```

## Where the details come from

The olive sleeve, the gloves, the harpoon gun and the lamp are those that the player sees in the game, and so is the hall. Her face, her hair and the rest of her clothes appear nowhere in the game and were chosen for the poster.

For the look of the place a screenshot can be given to the generator as a reference: `phases/phase-5/evidence/working_1_arrival.jpg`.

`title.jpg` is the picture at the top of the READMEs: the last shot of the teaser, with the poster beside the old sluice. It is taken from the finished film:

```
ffmpeg -ss 61 -i build/teaser/Poltva-teaser.mp4 -frames:v 1 -q:v 3 -map_metadata -1 tools/poster/title.jpg
```
