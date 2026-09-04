from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from typing import Optional, Literal, List
import joblib
import pandas as pd
import numpy as np
from feature_engineering import create_derived_features

model_pipeline = joblib.load("model_pipeline.pkl")

app = FastAPI(title="HEART DISEASE PREDICTION API (hospital location: Cleveland, Hungary, Switzerland, VA Long Beach)")


class PatientInput(BaseModel):
    age: float = Field(..., ge=28, le=77, description='나이 (28~77)')
    sex: Literal['Female', 'Male']
    dataset: Literal['Cleveland', 'Hungary', 'Switzerland', 'VA Long Beach']
    cp: Literal['non-anginal', 'typical angina', 'asymptomatic', 'atypical angina']
    trestbps: float = Field(..., ge=80, le=200, description='혈압 (80~200)')
    chol: float = Field(..., ge=85, le=600, description='콜레스테롤 (85~600)')
    fbs: bool
    restecg: Optional[Literal['normal', 'lv hypertrophy', 'st-t abnormality']] = None
    thalch: float = Field(..., ge=60, le=202, description='운동 부하 최대 심박수 (60~202)')
    exang: bool
    oldpeak: float = Field(..., ge=0, le=6.2, description='운동 대비 안정시 ST분절 하강 수치 (0~6.2)')
    slope: Optional[Literal['flat', 'upsloping', 'downsloping']] = None
    ca: float = Field(..., ge=0, le=3, description='형광투시(조영검사)로 확인된 주요 관상동맥 이상 개수(0~3)')
    thal: Optional[Literal['normal', 'reversable defect', 'fixed defect']] = None


class BatchPatientInput(BaseModel):
    patients: List[PatientInput]


num_cols = ['age', 'trestbps', 'chol', 'thalch', 'oldpeak', 'ca', 'risk_score']
cat_cols = ['sex', 'dataset', 'cp', 'fbs', 'restecg', 'exang', 'slope',
            'thal', 'age_over_threshold', 'on_the_contrary_1',
            'on_the_contrary_2', 'high_bps', 'high_chol', 'multiple_danger_signal',
            'low_thalch', 'high_oldpeak', 'probable_myocardial_ischemia',
            'ca_at_least_one']

BEST_THRESHOLD = 0.35


@app.get("/")
def root():
    return {"message": "Heart Disease Prediction API is running"}

def preprocess_input(patients: List[PatientInput]) -> pd.DataFrame:
    df = pd.DataFrame([p.model_dump() for p in patients])

    df['chol'] = np.log1p(df['chol'])
    df = create_derived_features(df)
    df = df[num_cols + cat_cols]
    return df

@app.post("/predict/batch")
def predict_batch(batch: BatchPatientInput):
    try:
        df = preprocess_input(batch.patients)

        probabilities = model_pipeline.predict_proba(df)[:, 1]
        preds = (probabilities >= BEST_THRESHOLD).astype(int)

        results = []
        for i in range(len(df)):
            results.append({
                "index": i,
                "predicted_disease": int(preds[i]),
                "predicted_label": "질환 의심" if preds[i] == 1 else "정상",
                "disease_probability": round(float(probabilities[i]), 4)
            })

        return {"count": len(results), "results": results}

    except Exception as e:
        raise HTTPException(status_code=500, detail=f"배치 예측 중 오류 발생: {str(e)}")
