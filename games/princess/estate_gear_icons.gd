extends RefCounted
## The three slot IDs use subdued silhouettes when no piece is equipped.
const SVG := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g stroke-linejoin="round" stroke-linecap="round">%s</g></svg>'
const BAND := 'M10 55C0 44 7 24 21 17Q39 8 49 22C58 35 48 53 34 59Q19 65 10 55ZM18 49Q26 56 37 46Q47 35 39 27Q31 20 21 30Q11 41 18 49Z'
const LEGS := 'M17 5H48L52 27L50 38L55 57L41 60L32 29L24 60L9 57L14 37L12 30Z'
const ART := {
	"ring": """
		<path stroke="#10203d" stroke-width="2.4" fill="#527090" fill-rule="evenodd" d="%s"/>
		<path fill="#839fbb" d="M9 49Q2 31 25 17L29 24Q12 30 9 49ZM15 47Q27 60 47 37Q40 59 22 56Q15 55 15 47Z"/>
		<path fill="#6586a5" stroke="#10203d" stroke-width="2.4" d="M24 16L32 6L49 5L59 17L44 34L31 28Z"/>
		<path fill="#97b1c9" d="M27 16L33 8L48 7L42 14L32 26Z"/>
		<path fill="#415e80" d="M32 26L42 14L56 17L44 31Z"/>
	""" % BAND,
	"dawn_ring": """
		<path stroke="#10203d" stroke-width="2.5" fill="#f0a338" fill-rule="evenodd" d="%s"/>
		<path fill="#a94929" d="M14 45Q10 36 21 24L29 25Q15 33 14 45ZM22 60Q48 55 49 28L52 32Q51 55 22 60Z"/>
		<path fill="#ffe274" d="M9 48Q3 31 24 17L29 22Q13 26 9 48ZM14 47Q27 62 47 34Q42 55 24 57Q16 57 14 47Z"/>
		<path stroke="#fffbd3" stroke-width="2" fill="none" d="M9 38Q11 28 21 22M19 52Q27 57 38 48"/>
		<path fill="#ffca53" stroke="#10203d" stroke-width="2.2" d="M16 10L29 13L39 3L53 7L59 21L49 31L52 44L39 36L28 35L25 23Z"/>
		<path fill="#fff7a8" d="M18 12L31 15L39 5L52 8L32 32Z"/>
		<path fill="#fff19d" d="M28 33L42 24L49 40L39 33Z"/>
		<path fill="#ff6745" stroke="#903136" stroke-width="1.8" d="M27 19L40 8L51 10L55 21L43 32L31 29Z"/>
		<path fill="#c92346" d="M32 28L40 19L51 11L54 21L43 31Z"/>
		<path fill="#ffac3d" d="M29 19L41 10L50 11L41 22L32 28Z"/>
		<path fill="#ffea83" d="M30 19L41 10L49 11L39 15L33 25Z"/>
		<path fill="#fffdeb" d="M37 10L39 17L46 19L39 21L37 28L35 21L28 19L35 17ZM11 39L13 45L20 47L13 49L11 56L9 49L3 47L9 45Z"/>
		<path fill="#ffe675" d="M8 13L10 17L14 19L10 20L8 25L7 20L3 19L7 17ZM54 46L56 51L61 52L56 54L54 59L53 54L48 52L53 51Z"/>
	""" % BAND,
	"spring_ring": """
		<path stroke="#10203d" stroke-width="2.5" fill="#789de6" fill-rule="evenodd" d="%s"/>
		<path fill="#405591" d="M14 45Q10 36 21 24L29 25Q15 33 14 45ZM22 60Q48 55 49 28L52 32Q51 55 22 60Z"/>
		<path fill="#b3f9ff" d="M9 48Q3 31 24 17L29 22Q13 26 9 48ZM14 47Q27 62 47 34Q42 55 24 57Q16 57 14 47Z"/>
		<path stroke="#f3ffff" stroke-width="2" fill="none" d="M9 38Q11 28 21 22M19 52Q27 57 38 48"/>
		<path fill="#4cd296" stroke="#10203d" stroke-width="2.2" d="M35 29Q14 30 14 6Q29 10 33 19L41 30Q52 23 61 22Q60 40 39 39Z"/>
		<path fill="#cfff85" d="M16 9Q18 23 31 26ZM43 35L59 24Q51 24 42 30Z"/>
		<path fill="#d5fcff" stroke="#10203d" stroke-width="2.2" d="M53 3Q53 33 39 36Q26 38 22 26Q20 14 53 3Z"/>
		<path fill="#197dbb" d="M50 7Q50 31 37 33Q25 34 25 24Q25 16 50 7Z"/>
		<path fill="#21dbc2" d="M49 8Q48 24 33 31Q14 24 49 8Z"/>
		<path fill="#9affcf" d="M49 8Q39 13 28 25Q25 17 49 8Z"/>
		<path fill="#fcffff" d="M34 12L36 18L42 20L36 22L34 28L32 22L26 20L32 18ZM16 44L18 50L24 52L18 54L16 60L14 54L8 52L14 50Z"/>
		<path fill="#b2ffc7" d="M20 29Q26 30 28 38Q19 39 20 29ZM49 57Q52 47 61 47Q59 56 49 57Z"/>
		<circle cx="7" cy="19" r="3" fill="#8ef8fa"/>
	""" % BAND,
	"top": """
		<path fill="#587897" stroke="#10203d" stroke-width="2.5" d="M21 5Q32 12 43 5L55 11L62 30L48 37L45 30L49 55L32 60L15 55L19 30L16 37L2 30L9 11Z"/>
		<path fill="#344f70" d="M21 6Q32 12 43 6Q32 34 21 6ZM14 14L19 30L16 35L7 31ZM45 30L50 14L57 31L48 35ZM19 30L32 37L45 30L46 43H17Z"/>
		<path fill="#91aec8" d="M4 29L10 12L21 7L27 16L15 14ZM37 16L43 7L54 12L60 29L49 14ZM18 50L32 54L46 50L47 54L32 58L17 54Z"/>
	""",
	"stone_top": """
		<path fill="#314775" stroke="#10203d" stroke-width="2.5" d="M9 15L22 9V4H42V9L55 15L61 32L49 38L46 32L51 54L39 61L32 54L25 61L13 54L18 32L15 38L3 32Z"/>
		<path fill="#7089a3" d="M19 40L31 46L24 58L17 53ZM45 40L33 46L40 58L47 53Z"/>
		<path fill="#fdb954" d="M24 6H40L36 14H28ZM16 40H48V46L32 51L16 46Z"/>
		<path fill="#ffeb9a" d="M17 41H47L34 45L32 49L30 45Z"/>
		<path fill="#526596" stroke="#10203d" stroke-width="2" d="M11 19L22 10L32 17L42 10L53 19L45 38L32 44L19 38Z"/>
		<path fill="#9ebdd2" d="M14 21L23 14L32 20V38L20 32ZM32 20L41 14L50 21L44 30Z"/>
		<path fill="#d2edf5" d="M16 21L22 16L32 21L23 20L19 28ZM34 21L42 16L48 21L41 20Z"/>
		<path fill="#f4ab44" stroke="#10203d" stroke-width="2.3" d="M2 26L6 13L19 7L24 14L19 23L12 31ZM62 26L58 13L45 7L40 14L45 23L52 31Z"/>
		<path fill="#fff3b6" d="M4 25L7 14L18 9L22 14L11 20ZM42 14L46 9L57 14L60 25L53 20Z"/>
		<path fill="#415781" d="M5 24L10 18L21 15L12 28ZM59 24L54 18L43 15L52 28Z"/>
		<path fill="#ffd460" stroke="#4c3146" stroke-width="1.9" d="M16 22L26 25L32 15L38 25L48 22L32 40Z"/>
		<path fill="#ff7939" d="M32 21L38 29L32 36L26 29Z"/>
		<path fill="#fffac9" d="M32 20L34 27L40 28L34 30L32 36L30 30L24 28L30 27Z"/>
	""",
	"tide_top": """
		<path fill="#207eaa" stroke="#10203d" stroke-width="2.5" d="M21 7L24 4H40L43 7L54 12Q54 22 62 37L49 44L45 33Q44 42 56 53L40 61L32 53L24 61L8 53Q20 42 19 33L15 44L2 37Q10 22 10 12Z"/>
		<path fill="#31cfcb" d="M4 36L12 13L21 9L29 17L16 22L13 34ZM60 36L52 13L43 9L35 17L48 22L51 34ZM19 42L30 44L24 58L11 52Z"/>
		<path fill="#234882" d="M23 8H41L32 30ZM15 16Q27 23 39 39L19 38ZM49 16L45 32L40 39L31 31ZM34 44L44 41L53 52L40 58Z"/>
		<path fill="#c3faff" d="M5 35L14 38L20 25L14 42L4 37ZM59 35L50 38L44 25L50 42L60 37ZM11 52Q19 54 25 48L23 58ZM53 52Q45 54 39 48L41 58Z"/>
		<path fill="#f1faff" stroke="#204471" stroke-width="1.6" d="M23 5L33 24L43 5L48 16L41 17L44 20L32 31L20 20L23 17L16 15Z"/>
		<path fill="#73cafa" d="M19 14L23 8L31 25L24 14ZM45 14L42 9L34 25L40 14Z"/>
		<path fill="#5af4df" d="M16 23Q27 27 32 35Q44 22 49 24Q44 25 44 35Q45 41 37 43Q32 44 30 41Q37 41 36 38Q36 35 32 38Q20 36 16 23Z"/>
		<path fill="#fff0ae" stroke="#234376" stroke-width="1.7" d="M32 19L38 27L32 35L26 27ZM19 37L32 40L45 37V42L32 46L19 42Z"/>
		<path fill="#25b8d9" d="M32 23L35 27L32 31L29 27Z"/>
		<path fill="#f3ffff" d="M48 6L50 12L56 14L50 16L48 22L46 16L40 14L46 12Z"/>
	""",
	"pants": """
		<path fill="#6080a0" stroke="#10203d" stroke-width="2.5" d="%s"/>
		<path fill="#395572" d="M18 7H47L48 16H16ZM23 21L32 25L41 21L35 31L42 58L32 27L22 58L29 31ZM11 50L24 53L23 58L11 56ZM53 50L40 53L41 58L53 56Z"/>
		<path fill="#96aec7" d="M17 16H23L14 29ZM47 16H41L50 29ZM26 7H38V15H26Z"/>
	""" % LEGS,
	"light_pants": """
		<path fill="#51558a" stroke="#10203d" stroke-width="2.5" d="%s"/>
		<path fill="#303263" d="M16 15L27 12L25 21L32 24L39 21L37 12L48 15L40 24L49 38L42 40L36 30L41 54L32 27L24 55L28 30L21 40L15 38L23 24Z"/>
		<path fill="#8e92c7" d="M16 18L24 18L19 32L14 30ZM48 18H40L45 32L50 30ZM15 36L21 38L17 50H12ZM49 36L43 38L47 50H52Z"/>
		<path fill="#aa5a37" stroke="#10203d" stroke-width="1.7" d="M16 5H48L50 15L32 18L14 15ZM14 30L27 33L25 39L12 36ZM50 30L37 33L39 39L52 36Z"/>
		<path fill="#ffdb81" d="M17 6H47L48 9H16ZM14 31L26 34L25 36L14 33ZM50 31L38 34L39 36L50 33Z"/>
		<path fill="#ffcf68" stroke="#70394a" stroke-width="1.8" d="M24 5H40L39 15L32 20L25 15ZM10 49L24 52V59L9 57ZM54 49L40 52V59L55 57Z"/>
		<path fill="#843e3d" d="M27 8H37L36 14L32 16L28 14Z"/>
		<path fill="#fff4bd" d="M33 9L39 10L39 12L33 13ZM11 50L23 53L22 56L10 53ZM53 50L41 53L42 56L54 53Z"/>
		<path fill="#ffe193" stroke="#57344e" stroke-width="1.5" d="M14 14L4 21L10 22L6 27L15 25L24 16ZM50 14L60 21L54 22L58 27L49 25L40 16Z"/>
		<path fill="#fff" d="M17 1L19 7L25 9L19 11L17 17L15 11L9 9L15 7Z"/>
	""" % LEGS,
	"wind_pants": """
		<path fill="#236588" stroke="#10203d" stroke-width="2.5" d="M18 4H46L48 14Q58 26 54 36L51 41L54 57L41 60L34 42L32 29L30 42L23 60L10 57L13 41L10 36Q6 26 16 14Z"/>
		<path fill="#153f6a" d="M15 16L26 19L23 25L31 24L25 39L14 45L11 35L18 30ZM49 16L38 19L41 25L33 24L39 39L50 45L53 35L46 30Z"/>
		<path fill="#26b3ac" d="M11 34Q9 22 18 14L25 18L17 32L23 29L16 40ZM53 34Q55 22 46 14L39 18L47 32L41 29L48 40ZM15 43L27 42L19 55L12 53ZM49 43L37 42L45 55L52 53Z"/>
		<path fill="#adfcec" d="M12 34L20 19L23 20ZM52 34L44 19L41 20ZM12 49L20 53L27 44L23 58L11 56ZM52 49L44 53L37 44L41 58L53 56Z"/>
		<path fill="#4ce8c6" stroke="#10203d" stroke-width="2" d="M18 5H46L49 16L18 23L14 17Z"/>
		<path fill="#edfff9" d="M18 7H44L16 15ZM17 18L46 10L40 15L19 21Z"/>
		<path fill="#52d7b7" stroke="#10203d" stroke-width="1.8" d="M19 17Q26 21 38 17Q54 13 61 31Q53 26 46 29Q31 35 19 17ZM22 17Q22 36 3 41Q9 35 5 30Q15 29 16 17Z"/>
		<path fill="#d1ffe7" d="M21 18Q32 22 40 18Q51 16 58 27Q48 21 42 24Q33 28 21 18ZM19 22Q17 32 7 37L8 32Z"/>
		<path fill="#ffdf7a" stroke="#183159" stroke-width="1.8" d="M20 10L29 17L21 26L13 19Z"/>
		<path fill="#0d839e" d="M20 14L25 17L21 22L17 19Z"/>
		<path fill="#fff" d="M48 3L50 9L56 11L50 13L48 19L46 13L40 11L46 9Z"/>
	""",
}

static var _icons: Dictionary[String, Texture2D] = {}

static func art(id: String) -> Texture2D:
	if _icons.has(id): return _icons[id]
	if not ART.has(id): return null
	var image := Image.new()
	if image.load_svg_from_string(SVG % ART[id]) != OK: return null
	var texture := ImageTexture.create_from_image(image)
	_icons[id] = texture
	return texture
