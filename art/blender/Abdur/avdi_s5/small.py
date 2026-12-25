import bpy,sys
D,*F=sys.argv[sys.argv.index("--")+1:]
for f in F:
    i=bpy.data.images.load(f"{D}/{f}.png"); i.pixels[0]; n=i.size[:]; i.file_format="JPEG"; i.filepath_raw=f"{D}/{f}.jpg"; i.save(); print(f,n)
