shader_type sky;
#include "res://games/cultivation/assets/painted_horizon.gdshaderinc"

void sky() {
	COLOR = painted_landscape(EYEDIR);
}
