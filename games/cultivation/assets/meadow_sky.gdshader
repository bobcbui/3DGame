shader_type sky;
#include "res://engine/rendering/landscape/painted_horizon.gdshaderinc"

void sky() {
	COLOR = painted_landscape(EYEDIR);
}
