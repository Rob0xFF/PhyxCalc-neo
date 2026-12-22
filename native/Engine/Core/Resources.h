#pragma once
#include <map>
#include <string>
inline const std::map<std::string,std::string> phyxResources = {
{":/settings/grammar", R"PHYX_RESOURCE(# Grammatik-Regeln (kontextfrei, epsilonfrei, sonst allgemein)
# ------------------------------------------------------------
# Regeln müssen bezüglich der Rückgabewerte gruppiert sein!
# Nichtterminierte Symbole in Normklammern z.B. |A|
# Terminierte Symbole außerhalb der Normklammern
# Linksseitige Symbole ohne Klammern vor dem =
#
#
# \~ = any character except =,:,@,...
# \* = any character
#
# Definition needs following outline:
#   Rule            |   functions
#S=|p3|              ; outputVariable
#S=|string|=|p3|     ; variableAdd
S=|string|=         ; variableRemove
S=|string|:=|p3|    ; constantAdd
S=|constant|:=      ; constantRemove
S=[|string|]        ; unitGroupAdd
S=[|unitGroup|]:=   ; unitGroupRemove
S=|string|:|unitGroup|=[|p3|]   ; unitCheckDimensionless, prefixAdd
S=|string|:|unitGroup|:i=[|p3|] ; unitCheckDimensionless, setInputOnlyFlag, prefixAdd
S=|prefix|:=                    ; prefixRemove
S=|string|=[]                           ; unitAdd                                                   //define base unit without unit system
S=|string|@|unitGroup|=[]               ; unitAdd                                                   //define base unit with unit system
S=|string|@|unitGroup|@|definitionPrefix|=[] ; unitAdd
S=|string|=[|p3|]                       ; unitAdd                                                   //define derived unit without unit system
S=|string|=[|unitSuffix|]               ; unitAdd
S=|string|=[[|p3|]]                    ; unitAdd
S=|string|@|unitGroup|=[|p3|]           ; unitAdd                                                   //define derived unit with unit system
S=|string|@|unitGroup|=[|unitSuffix|]    ; unitAdd
S=|string|@|unitGroup|=[[|p3|]]         ; unitAdd
S=|string|@|unitGroup|@|definitionPrefix|=[|p3|] ; unitAdd
S=|string|=[|p3|]|p3|                       ; unitAdd                                               //define offset unit without unit system
S=|string|@|unitGroup|=[|p3|]|p3|           ; unitAdd                                               //define offset unit with unit system
S=|string|@|unitGroup|@|definitionPrefix|=[|p3|]|p3| ; unitAdd
# Delphi 2.5.3 also permits the preferred SI prefix directly after @.
S=|string|@|definitionPrefix|=[] ; unitAdd
S=|string|@|definitionPrefix|=[|p3|] ; unitAdd
S=|string|@|definitionPrefix|=[|unitSuffix|] ; unitAdd
S=|string|@|definitionPrefix|=[[|p3|]] ; unitAdd
S=|string|@|definitionPrefix|=[|p3|]|p3| ; unitAdd
definitionPrefix=|prefix| ; bufferDefinitionPrefix
S=|string|(|parameters|)=|functionString|   ; bufferParameter, functionAdd                          //define function
S=|custom_function|=                               ; bufferParameter, functionRemove                       //remove function
S=|p3|->|convertTarget| ; unitConvert, unitClear, outputConvertedUnit
S=|p3|->[]         ; outputBaseUnits
convertTarget=|p3|  ; bufferParameter, conversionExpressionTarget
convertTarget=|unitSuffix| ; bufferParameter, conversionUnitTarget
convertTarget=|offsetUnit| ; bufferParameter, conversionUnitTarget
S=|p3|->hex         ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, bufferHexString, outputString
S=|p3|->oct         ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, bufferOctString, outputString
S=|p3|->bin         ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, bufferBinString, outputString
S=|p3|->_|radixBase| ; valueCheckComplex, outputRadix
radixBase=|n|       ; bufferParameter
radixBase=|n||n|    ; bufferParameter
radixBase=b         ; bufferParameter
radixBase=o         ; bufferParameter
radixBase=h         ; bufferParameter
radixBase=B         ; bufferParameter
radixBase=O         ; bufferParameter
radixBase=H         ; bufferParameter
S=|p1|              ; lowLevelRun
S=|p3|+             ; listAddStart, listValueSave
S=|p3|-             ; listSubStart, listValueSave
S=|p15|*            ; listMulStart, listValueSave
S=|p15|/            ; listDivStart, listValueSave
S=|p3|^             ; listPowStart, listValueSave
S=|p3||mod|         ; listModStart, listValueSave
S=|p3||bAND|        ; listBAndStart, listValueSave
S=|p3||bOR|         ; listBOrStart, listValueSave
S=|p3||bXOR|        ; listBXorStart, listValueSave
S=|p3||XAND|        ; listXandStart, listValueSave
S=|p3||AND|         ; listAndStart, listValueSave
S=|p3||NAND|        ; listNandStart, listValueSave
S=|p3||XOR|         ; listXorStart, listValueSave
S=|p3||OR|          ; listOrStart, listValueSave
S=|p3||NOR|         ; listNorStart, listValueSave
S=data([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex3, datasetCreateStep
S=data([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex2, datasetCreate
S=datalog([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex3, datasetLogCreateStep
S=datalog([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex2, datasetLogCreate
S=Data([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex3, datasetCreateStep
S=Data([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex2, datasetCreate
S=Datalog([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex3, datasetLogCreateStep
S=Datalog([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex2, datasetLogCreate
S=DATA([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex3, datasetCreateStep
S=DATA([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex2, datasetCreate
S=DATALOG([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex3, datasetLogCreateStep
S=DATALOG([|functionString|]|argumentSeparator||string||argumentSeparator||p3||argumentSeparator||p3|); valueCheckComplex2, datasetLogCreate

#Priority 1: sequential operator
p1=|p1|\;|p2|      ; lowLevelAdd
p1=|p2|

#Priority 2: assignement
p2=|string|=|p3|    ; lowLevelAssignment
# Standalone removal is handled by S, without pushing the old value.
p2=|variable|+=|p3| ; lowLevelCombinedAssignmentAdd
p2=|variable|-=|p3| ; lowLevelCombinedAssignmentSub
p2=|variable|*=|p3| ; lowLevelCombinedAssignmentMul
p2=|variable|/=|p3| ; lowLevelCombinedAssignmentDiv
p2=|variable|%=|p3| ; lowLevelCombinedAssignmentMod
p2=|variable|&=|p3| ; lowLevelCombinedAssignmentAnd
p2=|variable|\|=|p3| ; lowLevelCombinedAssignmentOr
p2=|variable|^=|p3| ; lowLevelCombinedAssignmentXor
p2=|variable|<<=|p3|; lowLevelCombinedAssignmentShiftLeft
p2=|variable|>>=|p3|; lowLevelCombinedAssignmentShiftRight
p2=|p3|             ; lowLevelOutput

#Priority 3: conditional
p3=|p4|?|p4|:|p4|                     ; unitCheckDimensionless3th, valueCheckInteger3th, conditionIfElse
p3=if|p4|then|p4|else|p4|             ; unitCheckDimensionless3th, valueCheckInteger3th, conditionIfElse
p3=IF(|p4||argumentSeparator||p4||argumentSeparator||p4|)               ; unitCheckDimensionless3th, valueCheckInteger3th, conditionIfElse
p3=|p4|

#Priority 4: logical OR and NOR
p4=|p4||OR||p5|         ; unitCheckDimensionless2, valueCheckInteger2, logicOr
p4=|p4||NOR||p5|          ; unitCheckDimensionless2, valueCheckInteger2, logicNor
p4=|p5|
OR=OR
OR=\|\|
NOR=NOR

#Priortiy 5: logical XOR
p5=|p5||XOR||p6|          ; unitCheckDimensionless2, valueCheckInteger2, logicXor
p5=|p6|
XOR=XOR

#Priortiy 6:logical AND and NAND
p6=|p6||AND||p7|        ; unitCheckDimensionless2, valueCheckInteger2, logicAnd
p6=|p6||NAND||p7|         ; unitCheckDimensionless2, valueCheckInteger2, logicNand
p6=|p7|
AND=AND
AND=&&
NAND=NAND

#Priortiy 7: logical XAND
p7=|p7||XAND||p8|         ; unitCheckDimensionless2, valueCheckInteger2, logicXand
p7=|p8|
XAND=XAND

#Priortiy 8: bitwise OR
p8=|p8||bOR||p9|        ; unitCheckDimensionless2, valueCheckInteger2, bitOr
p8=|p9|
bOR=bOR
bOR=\|

#Priortiy 9: bitwise XOR
p9=|p9||bXOR||p10|       ; unitCheckDimensionless2, valueCheckInteger2, bitXor
p9=|p10|
bXOR=bXOR
bXOR=^^

#Priority 10: bitwise AND
p10=|p10||bAND||p11|      ; unitCheckDimensionless2, valueCheckInteger2, bitAnd
p10=|p11|
bAND=bAND
bAND=&

#Priority 11: equality
p11=|p11|==|p12|        ; logicEqual
p11=|p11|!=|p12|        ; logicNotEqual
p11=|p12|

#Priority 12: relational
p12=|p12|<|p13|         ; valueCheckComplex2, unitCheckConvertible, logicSmaller
p12=|p12|>|p13|         ; valueCheckComplex2, unitCheckConvertible, logicGreater
p12=|p12|<=|p13|        ; valueCheckComplex2, unitCheckConvertible, logicSmallerOrEqual
p12=|p12|>=|p13|        ; valueCheckComplex2, unitCheckConvertible, logicGreaterOrEqual
p12=|p13|

#Priority 13: shift
p13=|p13|<<|p14|        ; unitCheckDimensionless2, valueCheckInteger2, bitShiftLeft
p13=|p13|>>|p14|        ; unitCheckDimensionless2, valueCheckInteger2, bitShiftRight
p13=|p14|

#Priority 14: additive
p14=|p14|+|p15|        ; unitCheckConvertible, valueAdd
p14=|p14|-|p15|        ; unitCheckConvertible, valueSub
p14=|p15|

#Priority 15: multiplicative
p15=|p15|*|p16|        ; unitMul, valueMul
# All adjacent factors share the postfix rules below.
p15=|p15|/|p16|        ; unitDiv, valueDiv
p15=|p15||mod||p16|    ; unitCheckDimensionless2, valueCheckInteger2, valueMod
p15=|p16|
p15=|p15||groupFactor| ; unitMul, valueMul
mod=mod

# Delphi TD / FD / FDU. Exponents and postfix operators bind to the
# adjacent factor. Two numbers require whitespace between them.
p15=|p15||spacedQuantity| ; unitMul, valueMul
spacedQuantity=|unitQuantity|
spacedNumber=|numberValue|
groupFactor=|spacedNumber|
groupFactor=|pi|
# Keep e as a standalone constant. A numeric exponent cannot fall back
# to an implicit product with e if its exponent is malformed.
groupFactor=|variable|
groupFactor=|constant|_
groupFactor=|function| ; valueWholeExpression
groupFactor=|custom_function| ; valueWholeExpression
groupFactor=(|p3|) ; valueWholeExpression
groupFactor=|groupFactor|^|p17| ; unitCheckDimensionless, unitPow, valuePow
groupFactor=|groupFactor|! ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueFaculty
groupFactor=|groupFactor|² ; valuePush2, unitPow, valuePow
groupFactor=|groupFactor|³ ; valuePush3, unitPow, valuePow

# Original PhyxCalc precedence (CalcUnit.pas FV/F0/VZ/EV): powers
# associate to the left, postfix factorial acts on the preceding power,
# and a leading sign applies after powers and postfix operators.
p16=|powerTerm|
p16=-|powerTerm| ; valueNeg
p16=+|powerTerm|
p16=~|powerTerm| ; unitCheckDimensionless, valueCheckInteger, bitInv
p16=!|powerTerm| ; unitCheckDimensionless, valueCheckComplex, logicNot
p16=|unitQuantity|
p16=-|unitQuantity| ; valueNeg
p16=+|unitQuantity|
# Delphi VZ applies a sign before an affine unit and normalizes it immediately.
p16=|numberValue||offsetUnit| ; attachUnit, normalizeQuantity
p16=+|numberValue||offsetUnit| ; attachUnit, normalizeQuantity
p16=|negativeCoefficient||offsetUnit| ; attachUnit, normalizeQuantity
negativeCoefficient=-|numberValue| ; valueNeg
offsetUnit=|unit| ; pushVariable
powerTerm=|powerTerm|^|p17| ; unitCheckDimensionless, unitPow, valuePow
powerTerm=|powerTerm|! ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueFaculty
powerTerm=|powerTerm|² ; valuePush2, unitPow, valuePow
powerTerm=|powerTerm|³ ; valuePush3, unitPow, valuePow
powerTerm=|p18|
powerTerm=|numberValue|
p17=|p18|
p17=|numberValue|
p17=-|p17| ; valueNeg
p17=+|p17|

#Priority 18: functions, postfix, variables, constants, pi

p18=(|p3|)          ; valueWholeExpression
p18=|pi|
p18=|euler|
p18=|variable|
p18=--|variable|     ; variablePreDec
p18=++|variable|     ; variablePreInc
p18=|variable|--     ; variablePostDec
p18=|variable|++     ; variablePostInc
p18=|constant|_
p18=|custom_function| ; valueWholeExpression
p18=|function|      ; valueWholeExpression
pi=π                 ; valuePi
pi=pi                ; valuePi
pi=Pi                ; valuePi
pi=PI                ; valuePi
euler=e              ; valueE

#Functions
# Delphi EX = E | Z PU. A sign or compound coefficient needs parentheses
# around the whole quantity, as in sin(-90°).
funcParam=|numberValue|
funcParam=+|numberValue|
funcParam=-|numberValue| ; valueNeg
funcParam=|shortQuantity|
funcParam=|p18|
funcParam=+|p18|
funcParam=-|p18|     ; valueNeg

function={|p3|}                ; unitToBaseValue
function=sin|funcParam|        ; unitCheckDimensionless, valueSin
function=Sin|funcParam|        ; unitCheckDimensionless, valueSin
function=SIN|funcParam|        ; unitCheckDimensionless, valueSin
function=arcsin|funcParam|     ; unitCheckDimensionless, valueArcsin
function=Arcsin|funcParam|     ; unitCheckDimensionless, valueArcsin
function=ARCSIN|funcParam|     ; unitCheckDimensionless, valueArcsin
function=asin|funcParam|       ; unitCheckDimensionless, valueArcsin
function=Asin|funcParam|       ; unitCheckDimensionless, valueArcsin
function=ASIN|funcParam|       ; unitCheckDimensionless, valueArcsin
function=cos|funcParam|        ; unitCheckDimensionless, valueCos
function=Cos|funcParam|        ; unitCheckDimensionless, valueCos
function=COS|funcParam|        ; unitCheckDimensionless, valueCos
function=arccos|funcParam|     ; unitCheckDimensionless, valueArccos
function=Arccos|funcParam|     ; unitCheckDimensionless, valueArccos
function=ARCCOS|funcParam|     ; unitCheckDimensionless, valueArccos
function=acos|funcParam|       ; unitCheckDimensionless, valueArccos
function=Acos|funcParam|       ; unitCheckDimensionless, valueArccos
function=ACOS|funcParam|       ; unitCheckDimensionless, valueArccos
function=tan|funcParam|        ; unitCheckDimensionless, valueTan
function=Tan|funcParam|        ; unitCheckDimensionless, valueTan
function=TAN|funcParam|        ; unitCheckDimensionless, valueTan
function=arctan|funcParam|     ; unitCheckDimensionless, valueArctan
function=Arctan|funcParam|     ; unitCheckDimensionless, valueArctan
function=ARCTAN|funcParam|     ; unitCheckDimensionless, valueArctan
function=atan|funcParam|       ; unitCheckDimensionless, valueArctan
function=Atan|funcParam|       ; unitCheckDimensionless, valueArctan
function=ATAN|funcParam|       ; unitCheckDimensionless, valueArctan
function=cot|funcParam|        ; unitCheckDimensionless, valueCot
function=Cot|funcParam|        ; unitCheckDimensionless, valueCot
function=COT|funcParam|        ; unitCheckDimensionless, valueCot
function=arccot|funcParam|     ; unitCheckDimensionless, valueArccot
function=Arccot|funcParam|     ; unitCheckDimensionless, valueArccot
function=ARCCOT|funcParam|     ; unitCheckDimensionless, valueArccot
function=acot|funcParam|       ; unitCheckDimensionless, valueArccot
function=Acot|funcParam|       ; unitCheckDimensionless, valueArccot
function=ACOT|funcParam|       ; unitCheckDimensionless, valueArccot
function=sec|funcParam|        ; unitCheckDimensionless, valueSec
function=Sec|funcParam|        ; unitCheckDimensionless, valueSec
function=SEC|funcParam|        ; unitCheckDimensionless, valueSec
function=arcsec|funcParam|     ; unitCheckDimensionless, valueArcsec
function=Arcsec|funcParam|     ; unitCheckDimensionless, valueArcsec
function=ARCSEC|funcParam|     ; unitCheckDimensionless, valueArcsec
function=asec|funcParam|       ; unitCheckDimensionless, valueArcsec
function=Asec|funcParam|       ; unitCheckDimensionless, valueArcsec
function=ASEC|funcParam|       ; unitCheckDimensionless, valueArcsec
function=csc|funcParam|        ; unitCheckDimensionless, valueCsc
function=Csc|funcParam|        ; unitCheckDimensionless, valueCsc
function=CSC|funcParam|        ; unitCheckDimensionless, valueCsc
function=arccsc|funcParam|     ; unitCheckDimensionless, valueArccsc
function=Arccsc|funcParam|     ; unitCheckDimensionless, valueArccsc
function=ARCCSC|funcParam|     ; unitCheckDimensionless, valueArccsc
function=acsc|funcParam|       ; unitCheckDimensionless, valueArccsc
function=Acsc|funcParam|       ; unitCheckDimensionless, valueArccsc
function=ACSC|funcParam|       ; unitCheckDimensionless, valueArccsc
function=sinh|funcParam|       ; unitCheckDimensionless, valueSinh
function=Sinh|funcParam|       ; unitCheckDimensionless, valueSinh
function=SINH|funcParam|       ; unitCheckDimensionless, valueSinh
function=arcsinh|funcParam|    ; unitCheckDimensionless, valueArcsinh
function=Arcsinh|funcParam|    ; unitCheckDimensionless, valueArcsinh
function=ARCSINH|funcParam|    ; unitCheckDimensionless, valueArcsinh
function=asinh|funcParam|      ; unitCheckDimensionless, valueArcsinh
function=Asinh|funcParam|      ; unitCheckDimensionless, valueArcsinh
function=ASINH|funcParam|      ; unitCheckDimensionless, valueArcsinh
function=cosh|funcParam|       ; unitCheckDimensionless, valueCosh
function=Cosh|funcParam|       ; unitCheckDimensionless, valueCosh
function=COSH|funcParam|       ; unitCheckDimensionless, valueCosh
function=arccosh|funcParam|    ; unitCheckDimensionless, valueArccosh
function=Arccosh|funcParam|    ; unitCheckDimensionless, valueArccosh
function=ARCCOSH|funcParam|    ; unitCheckDimensionless, valueArccosh
function=acosh|funcParam|      ; unitCheckDimensionless, valueArccosh
function=Acosh|funcParam|      ; unitCheckDimensionless, valueArccosh
function=ACOSH|funcParam|      ; unitCheckDimensionless, valueArccosh
function=tanh|funcParam|       ; unitCheckDimensionless, valueTanh
function=Tanh|funcParam|       ; unitCheckDimensionless, valueTanh
function=TANH|funcParam|       ; unitCheckDimensionless, valueTanh
function=arctanh|funcParam|    ; unitCheckDimensionless, valueArctanh
function=Arctanh|funcParam|    ; unitCheckDimensionless, valueArctanh
function=ARCTANH|funcParam|    ; unitCheckDimensionless, valueArctanh
function=atanh|funcParam|      ; unitCheckDimensionless, valueArctanh
function=Atanh|funcParam|      ; unitCheckDimensionless, valueArctanh
function=ATANH|funcParam|      ; unitCheckDimensionless, valueArctanh
function=coth|funcParam|        ; unitCheckDimensionless, valueCoth
function=Coth|funcParam|        ; unitCheckDimensionless, valueCoth
function=COTH|funcParam|        ; unitCheckDimensionless, valueCoth
function=arccoth|funcParam|     ; unitCheckDimensionless, valueArccoth
function=Arccoth|funcParam|     ; unitCheckDimensionless, valueArccoth
function=ARCCOTH|funcParam|     ; unitCheckDimensionless, valueArccoth
function=acoth|funcParam|       ; unitCheckDimensionless, valueArccoth
function=Acoth|funcParam|       ; unitCheckDimensionless, valueArccoth
function=ACOTH|funcParam|       ; unitCheckDimensionless, valueArccoth
function=sech|funcParam|        ; unitCheckDimensionless, valueSech
function=Sech|funcParam|        ; unitCheckDimensionless, valueSech
function=SECH|funcParam|        ; unitCheckDimensionless, valueSech
function=arcsech|funcParam|     ; unitCheckDimensionless, valueArcsech
function=Arcsech|funcParam|     ; unitCheckDimensionless, valueArcsech
function=ARCSECH|funcParam|     ; unitCheckDimensionless, valueArcsech
function=asech|funcParam|       ; unitCheckDimensionless, valueArcsech
function=Asech|funcParam|       ; unitCheckDimensionless, valueArcsech
function=ASECH|funcParam|       ; unitCheckDimensionless, valueArcsech
function=csch|funcParam|        ; unitCheckDimensionless, valueCsch
function=Csch|funcParam|        ; unitCheckDimensionless, valueCsch
function=CSCH|funcParam|        ; unitCheckDimensionless, valueCsch
function=arccsch|funcParam|     ; unitCheckDimensionless, valueArccsch
function=Arccsch|funcParam|     ; unitCheckDimensionless, valueArccsch
function=ARCCSCH|funcParam|     ; unitCheckDimensionless, valueArccsch
function=acsch|funcParam|       ; unitCheckDimensionless, valueArccsch
function=Acsch|funcParam|       ; unitCheckDimensionless, valueArccsch
function=ACSCH|funcParam|       ; unitCheckDimensionless, valueArccsch
function=exp|funcParam|        ; unitCheckDimensionless, valueExp
function=Exp|funcParam|        ; unitCheckDimensionless, valueExp
function=EXP|funcParam|        ; unitCheckDimensionless, valueExp
function=ln|funcParam|         ; unitCheckDimensionless, valueLn
function=Ln|funcParam|         ; unitCheckDimensionless, valueLn
function=LN|funcParam|         ; unitCheckDimensionless, valueLn
function=log10|funcParam|      ; unitCheckDimensionless, valueLog10
function=Log10|funcParam|      ; unitCheckDimensionless, valueLog10
function=LOG10|funcParam|      ; unitCheckDimensionless, valueLog10
function=log2|funcParam|       ; unitCheckDimensionless, valueLog2
function=Log2|funcParam|       ; unitCheckDimensionless, valueLog2
function=LOG2|funcParam|       ; unitCheckDimensionless, valueLog2
function=log|funcParam|(|p3|)  ; unitCheckDimensionless2, valueLogn
function=Log|funcParam|(|p3|)  ; unitCheckDimensionless2, valueLogn
function=LOG|funcParam|(|p3|)  ; unitCheckDimensionless2, valueLogn
function=logn(|p3||argumentSeparator||p3|) ; unitCheckDimensionless2, valueLogn
function=Logn(|p3||argumentSeparator||p3|) ; unitCheckDimensionless2, valueLogn
function=LOGN(|p3||argumentSeparator||p3|) ; unitCheckDimensionless2, valueLogn
function=root|funcParam|(|p3|) ; unitRoot, valueRoot
function=Root|funcParam|(|p3|) ; unitRoot, valueRoot
function=ROOT|funcParam|(|p3|) ; unitRoot, valueRoot
function=sqrt|funcParam|       ; unitSqrt, valueSqrt
function=Sqrt|funcParam|       ; unitSqrt, valueSqrt
function=SQRT|funcParam|       ; unitSqrt, valueSqrt
function=sqr|funcParam|        ; unitSqrt, valueSqrt
function=Sqr|funcParam|        ; unitSqrt, valueSqrt
function=SQR|funcParam|        ; unitSqrt, valueSqrt
function=abs|funcParam|        ; normalizeQuantity, valueAbs
function=Abs|funcParam|        ; normalizeQuantity, valueAbs
function=ABS|funcParam|        ; normalizeQuantity, valueAbs
function=\||p3|\|            ; normalizeQuantity, valueAbs
function=max(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueMax
function=Max(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueMax
function=MAX(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueMax
function=min(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueMin
function=Min(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueMin
function=MIN(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueMin
function=avg(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueAvg
function=Avg(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueAvg
function=AVG(|p3||argumentSeparator||p3|)   ; valueCheckComplex2, unitCheckConvertible, valueAvg
function=int|funcParam|        ; valueCheckComplex, normalizeQuantity, valueInt
function=Int|funcParam|        ; valueCheckComplex, normalizeQuantity, valueInt
function=INT|funcParam|        ; valueCheckComplex, normalizeQuantity, valueInt
function=trunc|funcParam|      ; valueCheckComplex, normalizeQuantity, valueTrunc
function=Trunc|funcParam|      ; valueCheckComplex, normalizeQuantity, valueTrunc
function=TRUNC|funcParam|      ; valueCheckComplex, normalizeQuantity, valueTrunc
function=floor|funcParam|      ; valueCheckComplex, normalizeQuantity, valueFloor
function=Floor|funcParam|      ; valueCheckComplex, normalizeQuantity, valueFloor
function=FLOOR|funcParam|      ; valueCheckComplex, normalizeQuantity, valueFloor
function=round|funcParam|      ; valueCheckComplex, normalizeQuantity, valueRound
function=Round|funcParam|      ; valueCheckComplex, normalizeQuantity, valueRound
function=ROUND|funcParam|      ; valueCheckComplex, normalizeQuantity, valueRound
function=ceil|funcParam|       ; valueCheckComplex, normalizeQuantity, valueCeil
function=Ceil|funcParam|       ; valueCheckComplex, normalizeQuantity, valueCeil
function=CEIL|funcParam|       ; valueCheckComplex, normalizeQuantity, valueCeil
function=sign|funcParam|       ; valueCheckComplex, normalizeQuantity, valueSign
function=Sign|funcParam|       ; valueCheckComplex, normalizeQuantity, valueSign
function=SIGN|funcParam|       ; valueCheckComplex, normalizeQuantity, valueSign
function=heaviside|funcParam|  ; valueCheckComplex, normalizeQuantity, valueHeaviside
function=Heaviside|funcParam|  ; valueCheckComplex, normalizeQuantity, valueHeaviside
function=HEAVISIDE|funcParam|  ; valueCheckComplex, normalizeQuantity, valueHeaviside
function=rand()          ; valueRand
function=Rand()          ; valueRand
function=RAND()          ; valueRand
function=rand            ; valueRand
function=Rand            ; valueRand
function=RAND            ; valueRand
function=rnd()           ; valueRand
function=Rnd()           ; valueRand
function=RND()           ; valueRand
function=rnd             ; valueRand
function=Rnd             ; valueRand
function=RND             ; valueRand
function=randi|funcParam|      ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueRandint
function=Randi|funcParam|      ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueRandint
function=RANDI|funcParam|      ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueRandint
function=rndi|funcParam|       ; valueCheckComplex, normalizeQuantity, valueInt, valueCheckInteger, valueCheckPositive, valueRandint
function=Rndi|funcParam|       ; valueCheckComplex, normalizeQuantity, valueInt, valueCheckInteger, valueCheckPositive, valueRandint
function=RNDI|funcParam|       ; valueCheckComplex, normalizeQuantity, valueInt, valueCheckInteger, valueCheckPositive, valueRandint
function=randg(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueRandg
function=Randg(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueRandg
function=RANDG(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueRandg
function=rndg(|p3||argumentSeparator||p3|)  ; valueCheckComplex2, unitCheckConvertible, valueRandg
function=Rndg(|p3||argumentSeparator||p3|)  ; valueCheckComplex2, unitCheckConvertible, valueRandg
function=RNDG(|p3||argumentSeparator||p3|)  ; valueCheckComplex2, unitCheckConvertible, valueRandg
function=re|funcParam|         ; complexReal
function=Re|funcParam|         ; complexReal
function=RE|funcParam|         ; complexReal
function=im|funcParam|         ; complexImag
function=Im|funcParam|         ; complexImag
function=IM|funcParam|         ; complexImag
function=arg|funcParam|        ; complexArg
function=Arg|funcParam|        ; complexArg
function=ARG|funcParam|        ; complexArg
function=norm|funcParam|       ; complexNorm
function=Norm|funcParam|       ; complexNorm
function=NORM|funcParam|       ; complexNorm
function=conj|funcParam|       ; complexConj
function=Conj|funcParam|       ; complexConj
function=CONJ|funcParam|       ; complexConj
function=polar(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, complexPolar
function=Polar(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, complexPolar
function=POLAR(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, complexPolar
function=bcd|funcParam|          ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueBcd
function=Bcd|funcParam|          ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueBcd
function=BCD|funcParam|          ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueBcd
function=tobcd|funcParam|        ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueToBcd
function=Tobcd|funcParam|        ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueToBcd
function=TOBCD|funcParam|        ; unitCheckDimensionless, valueCheckInteger, valueCheckPositive, valueToBcd
function=gcd(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueCheckInteger2, valueGcd
function=Gcd(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueCheckInteger2, valueGcd
function=GCD(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueCheckInteger2, valueGcd
function=lcm(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueCheckInteger2, valueLcm
function=Lcm(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueCheckInteger2, valueLcm
function=LCM(|p3||argumentSeparator||p3|) ; valueCheckComplex2, unitCheckDimensionless2, valueCheckInteger2, valueLcm
function=ans()            ; valueAns
function=Ans()            ; valueAns
function=ANS()            ; valueAns
function=ans              ; valueAns
function=Ans              ; valueAns
function=ANS              ; valueAns

# Unit suffixes follow the original PhyxCalc grammar: all factors after the
# slash belong to its denominator. Arithmetic / and * remain left-associative.
shortQuantity=|numberValue||unitSuffix| ; attachUnit
unitQuantity=|numberValue||unitSuffix| ; attachUnit
unitQuantity=(|p3|)|unitSuffix| ; attachUnit
baseCoefficient={|p3|} ; unitToBaseValue
unitQuantity=|baseCoefficient||unitSuffix| ; attachUnit
numberValue=|var| ; pushVariable
unitSuffix=|unitProduct|
unitSuffix=|unitProduct|/|unitProduct| ; unitDiv, valueDiv
unitSuffix=/|unitProduct| ; reciprocalUnit
unitProduct=|unitFactor|
unitProduct=|unitProduct|*|unitFactor| ; unitMul, valueMul
unitFactor=|unitAtom|
unitFactor=|unitAtom|^|unitExponent| ; unitPow, valuePow
unitFactor=|unitAtom|² ; valuePush2, unitPow, valuePow
unitFactor=|unitAtom|³ ; valuePush3, unitPow, valuePow
unitFactor=(|unitSuffix|)
unitAtom=|prefix||unit| ; pushVariable
unitAtom=|prefix|. ; pushDummyPrefix
unitExponent=|uint| ; bufferParameter, bufferValue, pushVariable
unitExponent=+|uint| ; bufferParameter, bufferValue, pushVariable
unitExponent=-|uint| ; bufferParameter, bufferValue, pushVariable

#Numbers
uint=|n|
uint=|n||uint|
uinte=|uint||e||uint|
int=|uint|
#int=|+-||uint|
inte=|int||e||int|
real=|int|
real=|int|.|uint|
real=.|uint|
# Decimal comma and decimal point are accepted; neither is grouping.
real=|int|,|uint|
real=,|uint|
reale=|real|
reale=|real||e||int|
reale=|real||e||+-||int|
hexpart=|nh|
hexpart=|nh||hexpart|
hex=0x|hexpart|
octpart=|no|
octpart=|no||octpart|
oct=0o|octpart|
binpart=|nb|
binpart=|nb||binpart|
bin=0b|binpart|
complex=|reale|     ; bufferParameter, bufferValue
complex=|i||reale|  ; bufferParameter, bufferValue
complex=|reale||i|  ; bufferParameter, bufferValue
complex=|i|         ; bufferParameter, bufferValue
#var=|complex||unit|
var=|complex|
var=|hex|       ; bufferParameter, bufferHex
var=|bin|       ; bufferParameter, bufferBin
var=|oct|       ; bufferParameter, bufferOct
var=|radixNumber| ; bufferParameter, bufferRadix
radixNumber=|radixDigits|_|radixBase|
radixNumber=|radixDigits|.|radixDigits|_|radixBase|
radixNumber=|radixDigits|,|radixDigits|_|radixBase|
radixNumber=.|radixDigits|_|radixBase|
radixNumber=,|radixDigits|_|radixBase|
radixDigits=|radixDigit|
radixDigits=|radixDigit||radixDigits|
radixDigit=|n|
radixDigit=a
radixDigit=b
radixDigit=c
radixDigit=d
radixDigit=e
radixDigit=f
radixDigit=g
radixDigit=h
radixDigit=i
radixDigit=j
radixDigit=k
radixDigit=l
radixDigit=m
radixDigit=n
radixDigit=o
radixDigit=p
radixDigit=q
radixDigit=r
radixDigit=s
radixDigit=t
radixDigit=u
radixDigit=v
radixDigit=w
radixDigit=x
radixDigit=y
radixDigit=z
radixDigit=A
radixDigit=B
radixDigit=C
radixDigit=D
radixDigit=E
radixDigit=F
radixDigit=G
radixDigit=H
radixDigit=I
radixDigit=J
radixDigit=K
radixDigit=L
radixDigit=M
radixDigit=N
radixDigit=O
radixDigit=P
radixDigit=Q
radixDigit=R
radixDigit=S
radixDigit=T
radixDigit=U
radixDigit=V
radixDigit=W
radixDigit=X
radixDigit=Y
radixDigit=Z
prefix=
#unit=|prefix||unit|
+-=+
+-=-
e=e
e=E
i=i
i=j
n=0
n=1
n=2
n=3
n=4
n=5
n=6
n=7
n=8
n=9
nh=0
nh=1
nh=2
nh=3
nh=4
nh=5
nh=6
nh=7
nh=8
nh=9
nh=A
nh=B
nh=C
nh=D
nh=E
nh=F
nh=a
nh=b
nh=c
nh=d
nh=e
nh=f
no=0
no=1
no=2
no=3
no=4
no=5
no=6
no=7
nb=0
nb=1

#Strings
chars+=|any+|
chars+=|any+||chars+|
charsFunc=|anyFunc|
charsFunc=|anyFunc||charsFunc|
chars=|any|
chars=|any||chars|
string="|chars+|"     ; bufferParameter, bufferString
string=|chars|       ; bufferParameter, bufferString
any+=\*
any=\~
anyFunc=\+

#Function parameters
parameter=|string|  ; pushFunctionParameter
parameters=|parameter|
parameters=|parameter||argumentSeparator||parameters|
parameters=
functionString=|charsFunc|; bufferParameter, bufferExpression

# Original comma argument separator; semicolon remains compatible with saved documents.
argumentSeparator=,
argumentSeparator=\;
)PHYX_RESOURCE"},
{":/settings/definitions.txt", R"PHYX_RESOURCE(//this file contains definitions of units and constants to be loaded a the start of phyxcalc

//define unit systems
[si]

//define prefixes
y:si=[1e-24]
z:si=[1e-21]
a:si=[1e-18]
f:si=[1e-15]
p:si=[1e-12]
n:si=[1e-9]
µ:si=[1e-6]
m:si=[1e-3]
c:si:i=[1e-2]
d:si:i=[1e-1]
da:si:i=[1e1]
h:si:i=[1e2]
k:si=[1e3]
M:si=[1e6]
G:si=[1e9]
T:si=[1e12]
P:si=[1e15]
E:si=[1e18]
Z:si=[1e21]
Y:si=[1e24]

//mathematic and physical units
°=[pi/180]  //Winkel: Grad
'=[1°/60]   //Winkel: Bogenminute
''=[1'/60]  //Winkel: Bogensekunde
%=[0.01]    //Hundertstel: Prozent
‰=[0.001]   //per mille
‱=[0.0001]  //per ten thousand
ppm=[1E-6]  //PartsPerMillion
m@si=[]     // length, meter
g@si@k=[]   // mass, kilogram
s@si=[]     // time, second
A@si=[]     // electric current, ampere
K@si=[]     // thermodynamic temperature, kelvin
cd@si=[]    // luminous intensity, candela
mol@si=[]   // amount of substance, mole
l@si=[0.001m^3]        //Liter
ha=[10000m^2]       //Fläche: Hektar
ar=[100m^2]         //Fläche: Ar (offizille Abkürzung: a)
min=[60s]           //Minute
h=[60min]           //Stunde
d=[24h]             //Tag
yr=[365.2425d]      //Jahr
N@si=[kg*m/s²]      //Kraft: Newton
Pa@si=[N/m^2]       //Druck: Pascal
J@si=[N*m]          //Energie: Joule
W@si=[J/s]          //Leistung: Watt
Wh@si@k=[1kW*h]         //Energie: Kilowattstunden
C@si=[A*s]          //Ladung: Coulomb
V@si=[J/C]          //elektrische Spannung: Volt
Ω@si=[V/A]          //elektrischer Widerstand: Ohm
S@si=[1/Ω]          //elektrischer Leitwert: Siemens
F@si=[C/V]          //elektrische Kapazität: Farad
H@si=[V*s/A]        //Induktivität: Henry
T@si=[V*s/m^2]      //magnetische Flussdichte: Tesla
Oe=[79.5775A/m]     //magnetische Feldstärke: Oersted
Hz@si=[1/s]         //Frequenz: Hertz
bar@si=[100kPa]     //Druck: Bar
Torr=[133.3224Pa]   //Druck: Torr
t=[1000kg]          //Masse: Tonne
lb=[0.453592kg]     //Masse: Pound (Pfund)
oz=[28.3495g]       //Masse: Ounce (Unze)
u=[1.6605402E-27kg] //Masse: atomare Masseneinheit
PS=[735.49875W]     //Leistung: Pferdestärke
cal@si=[4.1868J]    //Energie: Kalorie
gal=[3.785411784l]  //Volumen: gallon (US.liq.gal.)
in=[2.54cm]         //Länge: Inch (Zoll)
ft=[12in]           //Länge: foot (Fuß)
yd=[3ft]            //Länge: yard
mi=[1760yd]         //Länge: mile (Meile)
sm=[1852m]          //Länge: Seemeile
kn=[1sm/h]          //Geschwindigkeit: Knoten
AU=[149597870691m]  //Länge: Astronomische Einheit
pc=[206264.806AU]   //Länge: Parsec
°C=[1K]-273.15      //Temperatur: Grad Celsius
°F=[5/9*1K]-459.67*5/9 //Temperatur: Grad Fahrenheit
sr=[1]              //Raumwinkel: Steradiant (einheitenlos)
lm=[cd*sr]          //Lichtstrom: Lumen
lx=[cd*sr/m^2]      //Beleuchtungsstärke: Lux
dB=[]               //deziBel
Ah=[1A*h]           //Ladung: Amperestunden

//Währungseinheiten
€=[]                    //Währung: Euro
$=[0.782901433€]        //Währung: US-Dollar (Stand: Jänner 2012)
£=[1.20378924€]         //Währung: Britisches Pfund (Stand: Jänner 2012)
¥=[0.0102137321€]       //Währung: Japanischer Yen (Stand: Jänner 2012)
YUAN=[0.124000626€]     //Währung: Chinesischer Yuan (Stand: Jänner 2012)
SFr=[0.827064903€]      //Währung: Schweizer Franken (Stand: Jänner 2012)
CHF=[1SFr]              //Währung: Schweizer Franken (Stand: Jänner 2012)

//Informationseinheiten
[data]
k:data=[1e3]
M:data=[1e6]
G:data=[1e9]
T:data=[1e12]
P:data=[1e15]
E:data=[1e18]
Z:data=[1e21]
Y:data=[1e24]
Ki:data=[2^10]
Mi:data=[2^20]
Gi:data=[2^30]
Ti:data=[2^40]
Pi:data=[2^50]
Ei:data=[2^60]
Zi:data=[2^70]
Yi:data=[2^80]

bit@data=[]         //Datenmenge: Bit
b@data=[1bit]
Byte@data=[8bit]    //Datenmenge: Byte
B@data=[1Byte]

[data2]
k:data2=[2^10]
M:data2=[2^20]
G:data2=[2^30]

bps@data2=[1bit/s]        //Datenrate: Bit pro Sekunde

//Physikalische Konstanten
e:=1.60217733E-19C           //elektrische Elementarladung
eps0:=8.854187817E-12F/m     //elektrische Feldkonstante
µ0:=1.2566370614E-6H/m       //magnetische Feldkonstante
c:=299792458m/s              //Lichtgeschwindigkeit
c0:=c_                       //Lichtgeschwindigkeit
h0:=6.6260755E-34J*s         //Planck-Konstante
hbar:=h0_/(2*pi)             //Drehimpulsquantum
G0:=2*e_^2/h0_               //Leitwertquantum
NA:=6.0221367E23/mol         //Avogadro-Konstante
G:=6.67259e-11N*m^2/kg^2     //Gravitationskonstante
gn:=9.80665m/s^2             //Normalfallbeschleunigung
kB:=1.380658E-23J/K          //Boltzmann-Konstante
R:=8.314510J/(mol*K)         //molare Gaskonstante
me:=9.1093897E-31kg          //Ruhemasse des Elektrons
mn:=1.6749286E-27kg          //Ruhemasse des Neutrons
mp:=1.6726231E-27kg          //Ruhemasse des Protons
Z0:=376.7303135Ω             //Wellenwiderstand des Vakuums
Rinf:=1.0973731534E7/m       //Rydberg-Konstante

Lj=[1yr*c0_]                //Länge: Lichtjahr
eV@si=[e_*1V]                //Engergieeinheit: Elektronvolt
)PHYX_RESOURCE"},
{":/settings/symbols.txt", R"PHYX_RESOURCE(alpha;α
beta;β
gamma;γ
delta;δ
epsilon;ε
zeta;ζ
eta;η
theta;θ
iota;ι
kappa;κ
lambda;λ
my;μ
ny;ν
xi;ξ
omikron;ο
pi;π
rho;ρ
sigma;σ
tau;τ
ypsilon;υ
phi;φ
chi;χ
psi;ψ
omega;ω
ALPHA;Α
BETA;Β
GAMMA;Γ
DELTA;Δ
EPSILON;Ε
ZETA;Ζ
ETA;Η
THETA;Θ
IOTA;Ι
KAPPA;Κ
LAMBDA;Λ
MY;Μ
NY;Ν
XI;Ξ
OMIKRON;Ο
PI;Π
RHO;Ρ
SIGMA;Σ
TAU;Τ
YPSILON;Υ
PHI;Φ
CHI;Χ
PSI;Ψ
OMEGA,Ohm;Ω
EUR;€
USD;$
GBP;£
YEN;¥)PHYX_RESOURCE"}
};
