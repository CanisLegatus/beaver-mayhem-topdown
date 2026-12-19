extends SceneTree
# Assembly baked offline; no source scripts/GLBs, geometry construction or additional physics shipped.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args()
 var dir:=args[0]
 var out:="res://assets/metro_consists/neutral"
 for part:String in ["Pioneer","Service","Door","Gangway"]:
  var source:Array=JSON.parse_string(FileAccess.get_file_as_string(dir+"/"+part+".json"))
  var mesh:=ArrayMesh.new()
  for g:Dictionary in source:
   var a:=[];a.resize(Mesh.ARRAY_MAX)
   var positions:=PackedVector3Array();var normals:=PackedVector3Array()
   var uv:=PackedVector2Array();var uv2:=PackedVector2Array();var colors:=PackedColorArray()
   for i in range(0,g.p.size(),3):
    positions.push_back(Vector3(g.p[i],g.p[i+1],g.p[i+2]));normals.push_back(Vector3(g.n[i],g.n[i+1],g.n[i+2]))
   for i in range(0,g.uv.size(),2):
    uv.push_back(Vector2(g.uv[i],g.uv[i+1]));uv2.push_back(Vector2(g.uv2[i],g.uv2[i+1]))
   for i in range(0,g.c.size(),4):
    colors.push_back(Color(g.c[i],g.c[i+1],g.c[i+2],g.c[i+3]))
   a[Mesh.ARRAY_VERTEX]=positions;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors
   a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_TEX_UV2]=uv2;a[Mesh.ARRAY_INDEX]=PackedInt32Array(g.i)
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  if ResourceSaver.save(mesh,out+part+".res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 var img:=Image.load_from_file(dir+"/neutral_atlas.png");img.generate_mipmaps()
 var atlas:=PortableCompressedTexture2D.new()
 atlas.keep_compressed_buffer=true
 atlas.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.76)
 if ResourceSaver.save(atlas,out+".res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 quit()
