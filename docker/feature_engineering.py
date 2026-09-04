"""
heart_disease 프로젝트 - 파생변수 생성 모듈
"""


import pandas as pd


def create_derived_features(df: pd.DataFrame) -> pd.DataFrame:

    df = df.copy()

    # --- 개별 위험 신호 파생변수 ---
    df['age_over_threshold'] = (df['age'] >= 55).astype(int)

    df['on_the_contrary_1'] = (
        (df['cp'] == 'asymptomatic') & (df['exang'] == True)
    ).astype(int)

    df['on_the_contrary_2'] = (
        (df['cp'].isin(['typical angina', 'atypical angina'])) & (df['exang'] == False)
    ).astype(int)

    df['high_bps'] = (df['trestbps'] >= 140).astype(int)
    df['high_chol'] = (df['chol'] >= 200).astype(int)

    df['multiple_danger_signal'] = (
        (df['trestbps'] >= 140) & (df['chol'] >= 200) & (df['fbs'] == True)
    ).astype(int)

    df['low_thalch'] = (df['thalch'] < 129.65).astype(int)
    df['high_oldpeak'] = (df['oldpeak'] > 1.27).astype(int)

    df['probable_myocardial_ischemia'] = (
        (df['restecg'].isin(['lv hypertrophy', 'st-t abnormality'])) &
        (df['slope'].isin(['downsloping', 'flat']))
    ).astype(int)

    df['ca_at_least_one'] = (df['ca'] >= 1).astype(int)

    # --- risk_score 계산용 임시 변수 ---
    cp_asymptomatic = (df['cp'] == 'asymptomatic').astype(int)
    restecg_not_normal = (df['restecg'].isin(['lv hypertrophy', 'st-t abnormality'])).astype(int)
    fbs_true = (df['fbs'] == True).astype(int)

    df['risk_score'] = (
        df['age_over_threshold'] + cp_asymptomatic + df['high_bps'] + df['high_chol'] +
        fbs_true + df['low_thalch'] + df['high_oldpeak'] + restecg_not_normal +
        df['ca_at_least_one']
    ).astype(int)

    return df
