extends SceneTree
# Converts forge intermediates to native ArrayMesh resources.
func _initialize():
	var folder=OS.get_environment("NH_BUILD")
	if folder.is_empty():folder=ProjectSettings.globalize_path("res://.forge")
	var n=0
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".nhm"):continue
		var b=FileAccess.open(folder.path_join(file),FileAccess.READ)
		var total=b.get_32()
		var tri=b.get_32()
		var rigged=b.get_32()
		var a=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=b.get_buffer(total*12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL]=b.get_buffer(total*12).to_vector3_array()
		var bytes=b.get_buffer(total*4)
		var colors=PackedColorArray()
		colors.resize(total)
		for j in total:
			var k=4*j
			colors[j]=Color8(bytes[k],bytes[k+1],bytes[k+2],bytes[k+3])
		a[Mesh.ARRAY_COLOR]=colors
		a[Mesh.ARRAY_TEX_UV]=b.get_buffer(total*8).to_vector2_array()
		a[Mesh.ARRAY_TEX_UV2]=b.get_buffer(total*8).to_vector2_array()
		a[Mesh.ARRAY_INDEX]=b.get_buffer(tri*12).to_int32_array()
		if rigged:
			a[Mesh.ARRAY_BONES]=b.get_buffer(total*16).to_int32_array()
			a[Mesh.ARRAY_WEIGHTS]=b.get_buffer(total*16).to_float32_array()
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.resource_name=file.get_basename()
		if ResourceSaver.save(mesh,"res://assets/models/"+mesh.resource_name+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			printerr(file)
			quit(1)
			return
		n+=1
	print("Baked ",n," native meshes")
	quit()
