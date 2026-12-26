import pickle,glob,os,sys
D=sys.argv[sys.argv.index("--")+1]
for f in sorted(glob.glob(D+'/../C3_W204_work/cache/*.pkl')):
    d=pickle.load(open(f,'rb')); print("PK",os.path.basename(f), {k:(len(v) if hasattr(v,'__len__') else v) for k,v in d.items()})
