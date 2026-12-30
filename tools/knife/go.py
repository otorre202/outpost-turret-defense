import sys,importlib; import show
m=importlib.import_module(sys.argv[1]); t=m.take.run(); print('worst',t.worst,'screen',len(t.frames)/30)
mode=sys.argv[2] if len(sys.argv)>2 else 'sheet'
if mode=='sheet': show.render(t,n=30,out='/tmp/%s.jpg'%sys.argv[1],res=(320,200),cols=6)
elif mode=='side': show.render(t,n=30,out='/tmp/%s_side.jpg'%sys.argv[1],res=(320,200),cols=6,cam=((9,3.2,-3.2),(0,2.2,-3.2),50,0))
elif mode=='video': show.render(t,video=True,out='/tmp/%s.mp4'%sys.argv[1],res=(960,600))
