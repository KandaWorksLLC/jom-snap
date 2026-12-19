"""Converts FaceNet (Inception-ResNet-v1 trained on VGGFace2, from facenet-pytorch) into a Core ML model.

Input: a 160x160 RGB face crop. Output: `embedding`, 512 numbers with unit length. Two crops of the same
person give embeddings close together (cosine similarity high); different people are far apart.

Run by .github/workflows/face-model.yml on a Mac runner. Writes JomSnap/Resources/FaceEmbedder.mlpackage.
Licence note: facenet-pytorch code is MIT; the VGGFace2 weights come from a research dataset, so check the
terms (or swap in a commercially licensed model) before an App Store release.
"""
import numpy as np
import torch
import coremltools as ct
from coremltools.optimize.coreml import OpLinearQuantizerConfig, OptimizationConfig, linear_quantize_weights
from facenet_pytorch import InceptionResnetV1

OUT = "JomSnap/Resources/FaceEmbedder.mlpackage"


class Embedder(torch.nn.Module):
    def __init__(self):
        super().__init__()
        self.net = InceptionResnetV1(pretrained="vggface2", classify=False).eval()

    def forward(self, x):
        # Core ML hands pixels in 0...255; FaceNet expects (x - 127.5) / 128. Output is already L2-normalized.
        return self.net((x - 127.5) / 128.0)


model = Embedder().eval()
example = torch.rand(1, 3, 160, 160) * 255
with torch.no_grad():
    traced = torch.jit.trace(model, example)
    ref = model(example).numpy()

ml = ct.convert(
    traced,
    inputs=[ct.ImageType(name="face", shape=(1, 3, 160, 160), color_layout=ct.colorlayout.RGB)],
    outputs=[ct.TensorType(name="embedding")],
    convert_to="mlprogram",
    minimum_deployment_target=ct.target.iOS17,
    compute_precision=ct.precision.FLOAT16,
)
# 8-bit weights: about a quarter of the size, with no noticeable loss for matching.
ml = linear_quantize_weights(ml, OptimizationConfig(global_config=OpLinearQuantizerConfig(mode="linear_symmetric")))
ml.short_description = "Face embedding (FaceNet, VGGFace2) for recognizing Jom Snap! profiles"
ml.input_description["face"] = "160x160 RGB face crop"
ml.output_description["embedding"] = "512-d unit-length face embedding"
ml.save(OUT)

# Sanity check on the Mac runner: Core ML output must match PyTorch.
try:
    from PIL import Image
    img = Image.fromarray(example[0].permute(1, 2, 0).numpy().astype(np.uint8))
    with torch.no_grad():
        ref = model(torch.from_numpy(np.asarray(img).astype(np.float32)).permute(2, 0, 1)[None]).numpy()
    out = ct.models.MLModel(OUT).predict({"face": img})["embedding"].reshape(-1)
    cos = float(np.dot(out, ref.reshape(-1)) / (np.linalg.norm(out) * np.linalg.norm(ref)))
    print(f"Core ML vs PyTorch cosine similarity: {cos:.4f}")
    assert cos > 0.98, "converted model disagrees with PyTorch"
except ImportError:
    print("Skipping prediction check")
print("Saved", OUT)
