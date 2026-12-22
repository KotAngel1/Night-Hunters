shader_type sky;
#include "res://shaders/skyline.gdshaderinc"
void sky(){
	COLOR=horizon(normalize(EYEDIR));
}
