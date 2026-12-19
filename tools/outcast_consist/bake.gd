extends SceneTree
# Offline-only converter. User args are work dir and target project assets directory.
func _init()->void:
 var args:=OS.get_cmdline_user_args()
 var dst:=args[1].path_join("oss")
 var err:=0
 for part in ["Pioneer","Service","Door","Gangway"]:
  var f:=FileAccess.open(args[0].path_join(part+".buf"),FileAccess.READ)
  if not f:quit(1);return
  var mesh:=ArrayMesh.new()
  var count:=f.get_32()
  for s in count:
   var nv:=f.get_32()
   var ni:=f.get_32()
   var nl:=f.get_32()
   var a:=[];a.resize(Mesh.ARRAY_MAX)
   var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var uv:=PackedVector2Array();var uv2:=PackedVector2Array()
   var vf:=f.get_buffer(nv*12).to_float32_array();var nf:=f.get_buffer(nv*12).to_float32_array();var cf:=f.get_buffer(nv*16).to_float32_array();var uf:=f.get_buffer(nv*8).to_float32_array();var tf:=f.get_buffer(nv*8).to_float32_array()
   for i in nv:
    v.append(Vector3(vf[3*i],vf[3*i+1],vf[3*i+2]));n.append(Vector3(nf[3*i],nf[3*i+1],nf[3*i+2]))
    c.append(Color(cf[4*i],cf[4*i+1],cf[4*i+2],cf[4*i+3]));uv.append(Vector2(uf[2*i],uf[2*i+1]));uv2.append(Vector2(tf[2*i],tf[2*i+1]))
   a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_COLOR]=c;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_TEX_UV2]=uv2;a[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
   var lod:={}
   # Mid-range renderer-selected cut for the opaque lead shell only.
   if nl>0:lod[0.018]=f.get_buffer(nl*4).to_int32_array()
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lod)
  err|=ResourceSaver.save(mesh,dst+part+".res",ResourceSaver.FLAG_COMPRESS)
 var img:=Image.load_from_file(args[0].path_join("atlas.png"));img.generate_mipmaps()
 var texture:=PortableCompressedTexture2D.new()
 texture.keep_compressed_buffer=true
 texture.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.81)
 err|=ResourceSaver.save(texture,dst+".res",ResourceSaver.FLAG_COMPRESS)
 quit(err)
