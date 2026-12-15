"""Low-priority, local-only U2Net foreground extraction. Never run on the UI thread."""
import fcntl, json, sys, subprocess
from pathlib import Path
import numpy as np
import cv2
import onnxruntime as ort

directory = Path.home()/".local/share/rice-silhouette"
lock = (directory/"lock").open("w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    sys.exit()
options = ort.SessionOptions()
options.intra_op_num_threads = 2
cv2.setNumThreads(1)
net = ort.InferenceSession(str(directory/"u2netp.onnx"), options, providers=["CPUExecutionProvider"])

def outline(source):
    frame = subprocess.check_output(["ffmpeg","-loglevel","error","-threads","2","-i",source,
        "-frames:v","1","-vf","scale=640:-2","-f","image2pipe","-vcodec","png","-"],timeout=12)
    image = cv2.imdecode(np.frombuffer(frame,np.uint8),1)
    rgb = cv2.resize(image,(320,320))[:,:,::-1].astype(np.float32)/255
    x = ((rgb-[.485,.456,.406])/[.229,.224,.225]).transpose(2,0,1)
    mask = net.run(None,{net.get_inputs()[0].name:x[None].astype(np.float32)})[0].squeeze()
    if mask.max() < .83:
        return {}
    binary = (mask>.55).astype(np.uint8)
    contours = cv2.findContours(binary,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE)[0]
    main = max(contours,key=cv2.contourArea)
    area = cv2.contourArea(main)
    if not 3400 < area < 75500 or area < .62*binary.sum():
        return {}
    points = cv2.approxPolyDP(main,1.1,True).reshape(-1,2)
    if len(points)<12:
        return {}
    return dict(ratio=image.shape[1]/image.shape[0], points=points.tolist())

for source, dest in json.load(sys.stdin):
    target = Path(dest)
    if target.exists():
        continue
    try:
        data = outline(source)
        tmp = target.with_suffix(".tmp")
        tmp.write_text(json.dumps(data,separators=(",",":")))
        tmp.replace(target)
    except Exception as error:
        print(source,error,file=sys.stderr)
