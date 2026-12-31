"""Build the LiteRT inference graph. Learned weights are supplied on device.
Requires tflite==2.18.0, flatbuffers and numpy. No user data is embedded.
"""
from pathlib import Path
import flatbuffers as fb
import tflite as t

builder = fb.Builder(1024)


def vector(start, values, offsets=False):
    start(builder, len(values))
    for n in reversed(values):
        if offsets:
            builder.PrependUOffsetTRelative(n)
        else:
            builder.PrependInt32(n)
    return builder.EndVector()


def tensor(name, width):
    label = builder.CreateString(name)
    shape = vector(t.TensorStartShapeVector, [1, width])
    t.TensorStart(builder)
    t.TensorAddShape(builder, shape)
    t.TensorAddName(builder, label)
    t.TensorAddType(builder, t.TensorType.FLOAT32)
    return t.TensorEnd(builder)


tensors = vector(t.SubGraphStartTensorsVector, [
    tensor("worker", 3), tensor("fitted_weights", 3), tensor("stars", 1)
], True)
inputs = vector(t.OperatorStartInputsVector, [0, 1, -1])
outputs = vector(t.OperatorStartOutputsVector, [2])
t.FullyConnectedOptionsStart(builder)
opts = t.FullyConnectedOptionsEnd(builder)
t.OperatorStart(builder)
t.OperatorAddInputs(builder, inputs)
t.OperatorAddOutputs(builder, outputs)
t.OperatorAddBuiltinOptionsType(builder, t.BuiltinOptions.FullyConnectedOptions)
t.OperatorAddBuiltinOptions(builder, opts)
ops = vector(t.SubGraphStartOperatorsVector, [t.OperatorEnd(builder)], True)
features = vector(t.SubGraphStartInputsVector, [0, 1])
name = builder.CreateString("LabourLink preference regression")
t.SubGraphStart(builder)
t.SubGraphAddInputs(builder, features)
t.SubGraphAddOutputs(builder, outputs)
t.SubGraphAddOperators(builder, ops)
t.SubGraphAddTensors(builder, tensors)
t.SubGraphAddName(builder, name)
graphs = vector(t.ModelStartSubgraphsVector, [t.SubGraphEnd(builder)], True)
t.OperatorCodeStart(builder)
t.OperatorCodeAddBuiltinCode(builder, t.BuiltinOperator.FULLY_CONNECTED)
t.OperatorCodeAddDeprecatedBuiltinCode(builder, t.BuiltinOperator.FULLY_CONNECTED)
codes = vector(t.ModelStartOperatorCodesVector, [t.OperatorCodeEnd(builder)], True)
t.BufferStart(builder)
buffers = vector(t.ModelStartBuffersVector, [t.BufferEnd(builder)], True)
t.ModelStart(builder)
t.ModelAddVersion(builder, 3)
t.ModelAddSubgraphs(builder, graphs)
t.ModelAddBuffers(builder, buffers)
t.ModelAddOperatorCodes(builder, codes)
builder.Finish(t.ModelEnd(builder), file_identifier=b"TFL3")
target = Path(__file__).resolve().parents[1] / "android/app/src/main/assets/preference.tflite"
target.parent.mkdir(exist_ok=True, parents=True)
target.write_bytes(builder.Output())
print("Generated", target, target.stat().st_size, "bytes")
