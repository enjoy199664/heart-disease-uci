(완료일 2026/07/26)
# Heart Disease Prediction

임상 변수를 바탕으로 심장질환 여부를 예측하는 모델을 구축하는 데 있어, 이상치 포함 여부가 모델 성능에 차이를 주는 지 확인한 프로젝트. 별도로 학습한 이상치 탐지 모델 3종(Isolation Forest, DBSCAN, Autoencoder)의 합의 점수를 기반으로 이상치를 정의하고, 제거 전/후 모델 성능 차이를 비교. 

> 세부 EDA 과정, 변수별 통계 검정 결과, 병원별 비교 등 상세 내용은 [docs/DETAILED_ANALYSIS.md](docs/DETAILED_ANALYSIS.md) 참고

---

## FastAPI 체험 가능 (무료 서버라 첫 접속 시 1분 정도 걸릴 수 있음)
- 링크: [API 직접 테스트 해보기](https://heart-disease-uci.onrender.com/docs) 
- 입력변수는 브라우저 창 맨 아래에 'PatientInput'을 참고 바랍니다. 
- 데이터 변수 뜻은  [docs/DETAILED_ANALYSIS.md](docs/DETAILED_ANALYSIS.md)에 적혀 있습니다. 
- exang 변수는 True/False 값을 받습니다. 

- 한계점: 학습 데이터가 미국 임상 데이터인점과 오래전 데이터로 학습 되었기 때문에 실제 심장질환 여부 예측에 못미더운 점이 있습니다. 

## 핵심 결과

| 지표 | 값 |
|---|---|
| Recall (최적 임계값 0.35) | 0.87 |
| Precision | 0.80 |
| F1 | 0.83 |
| ROC-AUC | 0.85 |

- 4개 병원(Cleveland, Hungary, Switzerland, VA Long Beach) 데이터를 통합해 학습한 XGBoost 모델이 Cleveland 단독 학습 대비 AUC·F1 모두 소폭 우위 (AUC +0.011, F1 +0.0545)
- Isolation Forest·DBSCAN·Autoencoder 합의 기반 이상치(56개) 제거는 Recall을 오히려 약 0.007 낮춰, 이번 데이터에서는 이상치 제거가 성능 개선으로 이어지지 않음. 
- Test 기준 오분류율 약 19%(184명 중 35명), 이 중 FN 40% / FP 60%
- SHAP 기준 cp(흉통 유형), slope, thal, dataset, ca 등이 예측에 가장 크게 기여

## 사용 도구

BigQuery, SQL, R, Python (XGBoost, Random Forest), MLflow, Docker

## 데이터

**Heart Disease Data (UCI, 4개 병원 통합본)** — [Kaggle 링크](https://www.kaggle.com/datasets/redwankarimsony/heart-disease-data)

## 분석 흐름

1. BigQuery/SQL로 데이터 적재 및 초기 데이터 품질 확인 (결측치, 도메인상 유효하지 않은 값, 중복행)
2. 병원(지역)별로 나누어 타깃-독립변수 관계를 탐색하는 EDA 진행 (정규성 검증, 효과크기·Cramer's V 등 통계 검정 포함)
3. 도메인 기반 invalid value 처리 및 결측치 처리 (트리 모델 특성을 활용해 일부는 결측 그대로 학습)
4. 도메인 지식 기반 파생변수 11종 생성
5. Cleveland 단독 데이터 vs 전체 병원 데이터로 학습한 모델 성능 비교 → 전체 데이터 사용으로 결정
6. Isolation Forest, DBSCAN, Autoencoder 3종으로 다변량 이상치 탐지 → 합의 점수(0~3점) 기반으로 이상치 정의
7. 이상치 그룹과 정상 그룹 간 연속형·범주형 변수 비교
8. Random Forest, XGBoost 모델 학습 및 Recall 기준 파라미터 튜닝 (StratifiedKFold)
9. 이상치 제거 전후 모델 성능 비교
10. 과적합 점검, 임계값 최적화, 혼동행렬·Calibration·ROC 기반 사후 분석
11. SHAP으로 예측 기여 변수 확인

## 실험 관리 (MLflow)

로컬 mlflow로 실험 트래킹 진행

```bash
conda activate ds_base
mlflow ui --backend-store-uri sqlite:///heart_disease_mlflow.db --port 5002
```

```python
import mlflow
mlflow.set_tracking_uri("sqlite:///heart_disease_mlflow.db")
mlflow.set_experiment("heart_disease_xgb")
```

## Docker로 실행하기

```bash
cd docker
docker build -t heart-disease .
docker run -p 5000:5000 heart-disease
```

## 프로젝트 구조

```
heart-disease-uci/
├── README.md
├── docs/
│   └── DETAILED_ANALYSIS.md      # 상세 EDA, 통계 검정, 변수별 분석
├── sql/
│   ├── 01-1_sql_verify_data_quality.sql
│   └── 01-2_sql_create_target.sql
├── notebooks/
│   ├── 00_data_to_bigquery.ipynb
│   ├── 02_EDA.ipynb
│   ├── 03_data_preprocessing_and_feature_engineering.ipynb
│   ├── 04_detect_outliers.ipynb
│   └── 05_modeling.ipynb
├── mlops/
│   └── mlflow_setup.py
└── docker/
    ├── Dockerfile
    └── app.py
```

## 결과 요약

- 4개 병원 데이터를 통합해 학습한 XGBoost 모델이 Cleveland 단독 학습 대비 AUC·F1 모두 소폭 우위 (AUC +0.011, F1 +0.0545)
- Recall 최적화 기준 XGBoost 폴드 평균 Recall 0.8747로, RF(0.8623) 대비 근소 우위
- Isolation Forest·DBSCAN·Autoencoder 합의 기반 이상치(56개) 제거는 Recall을 오히려 약 0.007 낮춰, 이번 데이터에서는 이상치 제거가 성능 개선으로 이어지지 않음
- 최적 임계값(0.35) 적용 시 test 데이터 기준 F1 0.83, precision 0.80, recall 0.87
- Test 기준 오분류율 약 19%(184명 중 35명), 이 중 FN이 40%, FP가 60%
- Calibration 분석 결과 모델은 전반적으로 질환 확률을 과소 예측하는 경향
- ROC-AUC 0.8531로 양성/음성 구분 능력은 준수
- SHAP 기준 cp, slope, thal, dataset, ca 등이 예측에 가장 크게 기여했으며, 파생변수 일부(on_the_contrary, risk_score)도 상위권에 포함
