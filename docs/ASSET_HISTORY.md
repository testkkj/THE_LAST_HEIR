# 그래픽 제작 기록

내장 image_gen 도구를 사용했습니다. CLI/API 대체 경로는 사용하지 않았습니다. 외부 에셋 다운로드는 없습니다.

최종 게임 에셋:

- assets/courtyard.png — 바닥과 외곽 폐허 배경
- assets/outpost_atlas.png — 투명 배경의 시설·로봇 아틀라스. 위쪽 4칸: 회수장·창고·작업장·연구시설. 아래쪽 4칸: 회수 로봇·운반 로봇·제작 로봇·차단 잔해.

visual_game.gd가 원본 아틀라스의 각 셀을 런타임에 읽어 별도 요소로 표시합니다. 그림 파일 자체를 잘라 수정하거나 배경에 합성하지 않습니다. 도로·입자·짐·인간·AI 표시·한국어 UI는 코드로 그립니다.

## 아틀라스 최종 프롬프트

Use case: stylized-concept. Asset type: ONE production-ready transparent game sprite atlas, a strict FOUR COLUMN by TWO ROW grid of EIGHT separate sprites, equal rectangular cells, 2:1 landscape canvas. Isometric-like three-quarter orthographic camera, readable chunky hand-painted industrial game assets for THE LAST HEIR post-apocalyptic research outpost, weathered steel, amber practical lamps and cyan technology, appealing detailed toy-like forms. Top row from left to right: (1) a LOW pile of dismantled industrial scrap, old panels and a small broken motor, absolutely no natural minerals or crystals; (2) compact BLUE-GREY warehouse with orange doorway and low crates; (3) compact GREEN-GREY open assembly workbench with robotic arm and gears, not a tall building; (4) small research shelter with pale roof and CYAN screens and modest antenna, one-story, low. Bottom row left to right: (5) small YELLOW tracked salvage robot with drill/grabber, no human limbs; (6) small BLUE wheeled cargo robot with a flat empty rear platform; (7) small GREEN maintenance robot with two short functional tool arms; (8) low BLOCKING debris pile of broken concrete slabs and rusted beams, not a mountain. Every object must fit fully inside its own cell, isolated with at least 15% padding on every edge, centered near the middle, no overlap between cells. All ground contacts visible; modest short soft shadows only; consistent lighting from upper-left. The three robots same apparent size, much smaller than buildings in-world but drawn large in their atlas cells for detail. TRANSPARENT background, no ground tile, no decoration outside objects, no frames, no grid lines, NO TEXT, no numbers, no letters, no HUD, no watermark. This image will be sliced by a game engine into eight equal cells. Strictly four columns and two rows.

## 배경 최종 프롬프트

Use case: stylized-concept. Asset type: background terrain map for a playable 2D game, square composition. A quiet abandoned research campus courtyard ten years after collapse, viewed from elevated three-quarter orthographic game camera, detailed hand-painted isometric industrial game art, dusk but readable bright grey-brown dirt, old cracked concrete slabs and sparse moss. The central 85 percent of the image MUST be mostly OPEN EMPTY traversable ground with subtle small gravel and grass only, no large objects, no embedded roads, no structures, no buildings, no lamps in the central area. Interesting ruined low perimeter masonry, broken fence pieces and weeds confined to the very outer edges and corners. Coherent muted earthy palette with slate steel accents, gentle ambient shadows, fine readable texture, atmospheric distant ruined campus at the very top edge only. No crystals, no mineral nodes, no people, no robots, NO TEXT, no labels, no UI, no arrows, no watermark. Actual movable facilities, road tiles and robots will be rendered on top at runtime, so leave the ground clear. Do not paint any buildings or large objects on the playable ground.

## 그래픽 데모 3 · 남자와 AI

도구: 내장 image_gen, 투명 배경 생성. 외부 에셋 다운로드 없음.
최종 파일: assets/residents.png. 두 칸을 코드의 AtlasTexture로 나누어 표시하며 이미지 파일 자체는 수정하지 않았습니다.
프롬프트:

Use case: stylized-concept. Asset type: transparent game sprite atlas for a 2D postapocalyptic base automation game. Generate one square PNG sheet, strict TWO equal columns ONE row, generous transparent margins. Exactly TWO separate full body characters, no other objects, no lettering, no background, no ground plane. LEFT CELL: a modest ordinary middle aged male technician, slightly stooped but kind, salt and pepper short hair, weathered ochre brown work jacket over slate blue coveralls, dark sturdy boots, small tool pouch, holding a small handheld diagnostic tablet near waist, facing three quarter front right. RIGHT CELL: a small friendly obsolete AI companion robot, squat off white chunky enclosure on two small tread feet, distinct large dark CRT screen face with two cyan light eyes, cyan circular core, little articulated arms, a short antenna, facing three quarter front left. Both grounded standing, feet aligned same baseline, entire silhouettes separated and contained inside respective cells. Detailed hand painted game sprite style with crisp outlined silhouettes, worn metal and cloth, warm amber highlights and muted blue shadows, orthographic three quarter top down perspective matching an isometric industrial colony game. Clear readable silhouettes when displayed at 65 pixels tall. Not pixel art, not photorealistic, no humanoid android for AI. Genuine transparent alpha background.

## 그래픽 데모 4 · 생활 공간과 도로

도구: 내장 image_gen. 투명 배경 PNG 생성, 외부 에셋 다운로드 없음.
파일: assets/living_floor.png, assets/road_tiles.png.
원본 PNG는 수정하지 않았습니다. 도로는 2×2 AtlasTexture 영역으로 나누어 코드에서 회전 표시합니다.

생활 공간 최종 프롬프트:
Use case: stylized-concept. Asset type: floor-only rectangular habitat platform texture for a top-down 2D postapocalyptic industrial game. A weathered rectangular concrete and metal service patio seen nearly straight down, axis aligned rectangle, not isometric diamond. Warm muted gray olive worn square paving slabs, subtle dust and cracks, short amber edge lights and battered low metal edging ONLY at perimeter, a few small tufts of weeds by outer corners. It is a small inhabited research courtyard in abandoned ruins. Keep the entire interior EMPTY and WALKABLE, open continuous flooring with no buildings, no machines, no people, no furniture, no flower beds, no lettering, no ground outside the rectangle. Paint only a flat floor platform and its thin border, no walls that would obscure characters. Hand painted detailed realistic game sprite texture, matching a gritty industrial colony game, clear at 355 by 210 pixels. Full platform contained in image with thin genuine transparent margin, wide rectangular shape approximately 1.7:1.

도로 최종 프롬프트:
Use case: stylized-concept. Asset type: seamless modular ROAD TILE ATLAS for top-down 2D industrial ruin game, transparent PNG, exactly TWO columns TWO rows of equal square cells, no gaps, no labels, no background. Each cell has a worn tan-gray concrete slab path 60 percent tile width, dark metal curb strips, small bolt details, sparse dust. Paths reach EXACTLY the edges of each cell where they connect, with identical width and colors, so tiles seamlessly connect. Outside the path within each tile is genuine alpha transparency. TOP LEFT: straight path NORTH to SOUTH. TOP RIGHT: 90 degree corner NORTH to EAST. BOTTOM LEFT: T junction NORTH EAST SOUTH (open toward right, solid curb on left). BOTTOM RIGHT: four way cross NORTH EAST SOUTH WEST. No diagonal perspective, orthographic top down, no arrows, no lines painted in road center, no text, no pedestrians, no vehicles, no shadows outside tile. Hand painted detailed game texture, readable reduced to 40 pixel square tiles. Strict two by two grid covering the entire canvas, all four tiles equally scaled.

## 그래픽 데모 5 · 바닥 접지감 수정

도구: 내장 image_gen 편집, 투명 배경 유지.
입력: assets/living_floor.png. 최종: assets/living_ground.png.
원본 파일은 보존했습니다. 도로 파일은 추가 생성하거나 편집하지 않았으며 기존 도로 포장면을 런타임의 draw_texture_rect_region으로 일정한 폭의 도형에 표시합니다.
최종 바닥 편집 프롬프트:
Edit target: attached rectangular floor game sprite. Replace ALL the continuous metal frame, corner bolts, amber border lights and perfect rectangular edge with broken uneven paving edges blending into earth, scattered small gravel and sparse low weeds. Make it look like a patch of old paving lying flush with a dusty ruined courtyard, NEVER a raised platform, floating slab, UI panel or island. Preserve the muted dusty gray beige square concrete slabs in the center, hand painted detailed top-down orthographic game texture, wide approximately 1.7:1 composition. The outer 10 percent perimeter must become irregular scattered dirt and stones fading to genuine transparent alpha, with no hard outline, no dark cast shadow, no border. Include a narrow broken paving approach extending a little from the TOP RIGHT edge to connect to the surrounding courtyard. Interior remains EMPTY and flat, no buildings, no characters, no furniture, no text, no flower beds. Genuine transparent background. This will be placed at 355x210 pixels under existing game characters and a small lab.

## 그래픽 데모 6 · 발전기와 송신기

내장 image_gen 도구, 투명 배경, 신규 아틀라스 1장.
최종 파일: assets/power_signal.png.
코드의 AtlasTexture 영역으로 정지·가동 상태를 구분하며 원본 PNG를 수정하지 않았습니다. 생성 결과의 실제 행 위치에 맞춰 약 44.5% 지점에서 두 행을 나눠 표시합니다.
최종 프롬프트:
Use case: stylized-concept. Transparent game sprite atlas, strict TWO columns TWO rows equal cells, four isolated full objects with generous clear margins, same orthographic three-quarter top-down perspective as a hand painted postapocalyptic industrial colony game, worn realistic metal, crisp readable outlines at 130 pixels. TOP LEFT: compact old backup generator on a concrete pad, large circular exposed fan, squat diesel turbine housing, heavy orange gray casing, cable sockets, OFF state dark lights and stationary blades. TOP RIGHT: EXACT SAME generator design and framing and scale, ON state warm amber indicator lamps, subtle bright fan core and clean yellow electrical status lights, no big particles. BOTTOM LEFT: separate salvage radio transmitter tower, short lattice mast on a small square equipment base, parabolic dish and antenna rods, grey weathered steel, teal control box, OFF state no lights. BOTTOM RIGHT: EXACT SAME transmitter design and framing and scale, ON state small cyan indicator lights and a subtle cyan dish center. Generator and transmitter visually VERY different, not a laboratory building, no humanoids, no robots, no extra objects. Each sprite entirely contained in its own equal cell, feet at same relative baseline within cell, transparent background genuine alpha, no ground plane except small integrated base, no scene, no text, no arrows, no labels, no watermarks. Four sprites only. Two rows, two columns.

## 자동화 성장 실험 1

새로운 이미지 생성 없이 기존 배경·시설·인물·로봇 그림을 재사용했습니다. 철거 로봇은 회수 로봇 그림의 런타임 색상 변형과 철거 작업 표시를 임시 사용합니다. 제작 로봇 II는 기존 그림에 II 표식을 추가했습니다.

## 데모 RC1 · 전용 로봇

내장 image_gen 도구로 투명 배경 2열 아틀라스를 신규 생성했습니다.
최종 파일: assets/special_robots.png. 왼쪽 철거 로봇, 오른쪽 제작 로봇 II.
원본 PNG를 변경하지 않고 런타임에서 영역을 분리합니다.
최종 프롬프트:
Use case: stylized-concept. Asset type: two-character transparent sprite atlas for a 2D top down postapocalyptic industrial colony automation game. Strict TWO equal columns ONE row, exactly one FULL robot in each column, generous transparent padding, both entirely contained and separate, same foot baseline. LEFT: a dedicated compact demolition robot on heavy short caterpillar tracks, weathered graphite gray armor with faded brick-red panels, powerful hydraulic breaker hammer arm pointed diagonally downward and a small gripping claw, protective steel roll cage, amber sensor eye, tiny yellow black hazard strips. It must look different from a yellow mining drill rover: thick demolition hammer instead of drill, reinforced squat body. RIGHT: upgraded tier two compact crafting robot on small treads, emerald green body with white ceramic panels, two precise articulated tool arms, cyan light core and a small blue display eye, clearly more refined than a simple box robot. No people, no buildings, no text, no labels, no ground background, no particles. Hand painted detailed game sprite style with crisp readable silhouette, worn metal, muted earthy highlights, orthographic three quarter top down view. Both read clearly when rendered at 62 pixels tall. Genuine transparent alpha background, not pixel art, not photorealism, no logos or watermark.

## 거점 001 데모 완성판

추가 이미지 생성 없이 기존 아틀라스를 재사용했습니다.
생산 연결 표시, 시설 효과, 운송 상자는 Godot 코드로 표시합니다.

## Demo 002 · 작업자와 보급 플랫폼

내장 image_gen으로 투명 배경 신규 아틀라스를 생성했습니다.
파일: assets/workers.png. 빈손 이동, 공구 작업, 상자 운반, 보급 차체 순서입니다.
원본 이미지는 수정하지 않고 Godot에서 영역을 분리합니다.
최종 프롬프트:
Transparent sprite atlas for a hand painted top down postapocalyptic colony game. STRICT FOUR EQUAL COLUMNS ONE ROW, separate full characters with generous transparent padding, identical baseline, orthographic three quarter overhead view. First three columns show the SAME ordinary middle aged male researcher: short graying brown hair, muted ochre work jacket, charcoal trousers, worn boots. COLUMN 1: walking empty handed with both arms free, NO tablet, NO device. COLUMN 2: bending slightly working with a small hand salvage pry tool, NO tablet. COLUMN 3: carrying a weathered small metal scrap crate with BOTH hands in front of torso, NO tablet. COLUMN 4: squat graphite gray and faded brick red tracked delivery rover with amber eye, same industrial demolition chassis but hammer detached and replaced by a clearly visible flat cargo platform holding a wooden supply crate secured with blue straps. Entire robot contained in column. Crisp silhouettes readable at 65 pixels, detailed painted worn metal, subdued earthy palette. Absolutely no scenery, no ground plane, no text, no labels, no shadows outside characters, genuine transparent alpha. Four isolated figures only.

## Demo 004 · 자원/보급/플랫폼/기록소 아틀라스

내장 image_gen, 투명 배경, assets/colony_assets.png.
원본을 수정하지 않고 런타임 AtlasTexture로 영역을 분리했습니다.
프롬프트:
Use case: stylized-concept. Transparent game asset atlas for THE LAST HEIR postapocalyptic top down automation colony. STRICT THREE equal columns TWO equal rows, six isolated objects, each object completely within own cell, large transparent padding no overlaps. TOP LEFT: readable dark metal scrap chunk resource icon, copper and graphite. TOP CENTER: readable steel gear and small industrial component resource icon with cyan indicator. TOP RIGHT: readable recovered electronic circuit module resource icon with teal green board and amber chip. BOTTOM LEFT: rugged packed supply crate, weathered metal and wood, blue straps, latch and stamped geometric blue symbol NO letters, three-quarter top-down, compact isolated. BOTTOM CENTER: EMPTY low cargo loading platform on integrated concrete slab, steel frame, weathered yellow corner safety paint, small cargo crane arm and single warm lamp at back edge, front and middle deck fully clear to stack supplies. BOTTOM RIGHT: compact ruined archive terminal building on small integrated base, weathered gray walls, cyan glass memory cabinet and tilted solar panel, industrial modest scale, not a futuristic skyscraper. Consistent crisp hand painted game sprites, muted earth palette, worn metal, same orthographic elevated three-quarter angle, clear silhouette at small size. NO backgrounds, NO ground plane except integrated facility bases, NO text, NO labels, NO watermark, genuine transparent alpha. Exactly six items.

## Demo 005 · 외곽 배경

내장 image_gen, 불투명 배경, assets/frontier_ground.png.
건물과 장애물은 게임에서 별도로 배치했습니다.
프롬프트:
Hand painted game BACKGROUND terrain for a top down 2D postapocalyptic industrial outpost map, orthographic nearly straight down, landscape 4:3 composition. The outer edge contains abandoned low concrete utility buildings, rusted fencing, cracked concrete, dark roofless fragments and modest vegetation. CENTRAL 80 percent is OPEN FLAT EMPTY asphalt and dusty concrete with only subtle small cracks and stains, no upright obstacles or objects in this central area. One broad faint derelict horizontal street through middle and faint vertical service lanes. Desaturated blue gray asphalt contrasts warm dusty ground of a first colony map. Daylight soft even light, restrained orange highlights near edge only. This is a clean gameplay ground plate; buildings, resource piles, robots, UI and all obstacles will be placed later by code. No text, no grid, no arrows, no people, no robots, no interface, no watermarks, no strong perspective, no epic scene or giant ruins, no extreme darkness. Readable spacious composition.

## Demo 006
No new image generation or external assets. Existing demolition robot, flatbed carrier, rubble, circuit icons and frontier ground are reused. Live site piles and assignment rings are drawn in Godot.

## Demo 007
Existing assets reused. Facility visibility follows actual construction state. Empty sites and construction progress are drawn in Godot; no external or newly generated images.

## Demo 008
No new image generation. Existing cargo/hammer robot sprites now follow paid installed equipment rather than current task.

## Demo 009
No new generated or external assets. The existing green robot sprite represents dedicated constructor06. Real travel, project work and outcomes are drawn from simulation state.
