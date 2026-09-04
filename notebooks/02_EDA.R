# 데이터 불러오기
library(bigrquery)
library(readr)
library(dplyr)
library(effectsize)
bq_auth()

project_id <- "heart-disease-497708"

sql <- "
SELECT *
FROM `heart-disease-497708.heart_disease.target_df`
"

tb <- bq_project_query(project_id, sql)

df <- bq_table_download(tb)

View(df)
write_csv(df, "df_raw.csv")
df <- read_csv("C:/Users/USER/Desktop/포트폴리오/heart-disease-uci/df_raw.csv")


# 말이 안되는 데이터 재확인
# sql에서 발견한 3가지 경우: 
# trestbps: 심박수 0 이하 1개 
# chol: 혈중 콜레스테롤 0 이하 172개
# oldpeak: 안정 시 ST 하강 수치 음성값 12개 
View(df %>% filter(chol <= 0))
df %>% filter((trestbps <= 0))
df %>% filter(oldpeak < 0)
unique(df$dataset)
table(df$dataset)
table(df$dataset[df$chol <= 0])
table(df$dataset[df$oldpeak < 0])
# dataset = Switzerland 출신 데이터들은 콜레스테롤 수치가 모두 0 이하 -> 해당 병원 콜레스테롤 수치 미제공 의심. 모든 값을 결측으로 변경
# dataset = Switzerland 출신 데이터들로 부터 oldpeak 음성값 11개가 발생 -> 단순 오류라고 판단하여 dataset = Switzerland 평균으로 대체 예정
# dataset = VA Long Beach 200개 데이터 중 49개가 콜레스테롤이 0 이하 -> 모델링 전 dataset = VA Long Beach 집계 iterative imputer로 처리 예정
# dataset = VA Long Beach 200개 데이터 중 1개가 oldpeak이 음성 -> 딱 한 행이기 때문에 dataset = VA Long Beach 평균으로 대체 예정
# trestbps <= 0 (id:754) 환자는 단순 누락일 가능성 -> 딱 한 행이기 때문에 dataset = VA Long Beach 평균으로 대체 예정
# Switzerland와 VA Long Beach 출신 데이터들의 대체적인 데이터 품질이 좋지 않음, 특히 Switzerland
df$chol[df$dataset == "Switzerland"] <- NA





# 결측치 (제일 많던 컬럼 위주)
# slope 309개
# ca 611개
# thal 486개
table(df$dataset[is.na(df$slope)])
table(df$dataset[is.na(df$ca)])
table(df$dataset[is.na(df$thal)])
table(df$dataset[is.na(df$thalch)])
table(df$dataset[is.na(df$exang)])
table(df$dataset[is.na(df$fbs)])
table(df$dataset[is.na(df$trestbps)])
table(df$dataset[is.na(df$chol)])
table(df$dataset[is.na(df$oldpeak)])
nrow(df_H)
# 선 결론: 대부분 결측치는 Switzerland와 VA Long Beach에서 발생

# hungary 293개 데이터 중 thal 265개, ca 290개, slope 189개, thalch 1개, exang 1개, fbs 8개, trestbps 1개, chol 23개 
# Switzerland 123개 데이터 중 thal 52개, ca 118개, slope 17개, thalch 1개, exang 1개, fbs 75개, trestbps 2개, chol 123개 (0 = 결측치), oldpeak 6개 
# VA Long Beach 200개 데이터 중 thal 166개, ca 198개, slope 102개, thalch 53개, exang 53개, fbs 7개, trestbps 56개, chol 7개, oldpeak 56개
# ca 변수의 경우 dataset = Cleveland을 제외한 나머지 지역은 대부분 결측. 따라서 Cleveland 기준으로만 분석이 가능 (모든 데이터를 사용해도 Cleveland 기준으로 편향될 가능성이 높음)
# thal의 경우 Hungary와 VA long beach 지역을 중심으로 하는 분석은 샘플이 적어서 하는 의미가 많이 퇴색될 수 있음 








# 기술 통계
num_cols <- c("age", "trestbps", "chol", "thalch", "oldpeak")
summary(df[num_cols])







# 정규성 검증 
par(mfrow = c(2, 2))

for (col in num_cols) {
  qqnorm(df[[col]], main = paste("QQplot:", col))
  qqline(df[[col]])
}
# age와 thalch 제외 모든 변수가 정규성이 확실히 어긋난 모습. 
# age와 thalch 또한 양끗 데이터 분포가 약간 어긋나기 때문에 추가 통계 검증이 필요 





# 추가 정규성 검증 
shapiro.test(df$age)
shapiro.test(df$thalch)
# 두 분포 모두 정규성 기각. 다만 샤피로 검정은 표본 크기에 매우 민감하다
# 하지만 qqplot 확인 결과, age와 thalch 분포가 정규분포에 가깝다. 





# 연속형 변수 히스토 그램 
for (col in num_cols) {
  hist(df[[col]], col = 'lightblue', main = paste("Histogram:", col))
}





# 지역 나누기 (지역 특성을 배제하고 타깃과 변수들의 관계가 모두 같은가?)
# 고려사항: 
# 1. ca 변수의 경우 cleveland 기준으로만 해석
# 2. thal 변수의 경우 Hungary와 VA long beach 지역을 제외하고 해석
# 3. chol 변수의 경우 Switzerland를 제외하고 해석
df_C <- df %>% filter(dataset == 'Cleveland')
df_H <- df %>% filter(dataset == 'Hungary')
df_S <- df %>% filter(dataset == 'Switzerland')
df_V <- df %>% filter(dataset == "VA Long Beach")

table(df_C$has_disease) # 정상 165명, 심장병 139명
table(df_H$has_disease) # 정상 187명, 심장병 106명 
table(df_S$has_disease) # 8명을 제외한 나머지 115명 전부 심장병 (심한 쏠림) 
table(df_V$has_disease) # 51명을 제외한 나머지 149명 전부 심장병  
prop.table(table(df$dataset, df$has_disease), margin = 1) # 병원별 심장질환 비율





# 병원 별 심장질환 유무에 따른 나이 분포
par(mfrow = c(1,1))
    
boxplot(
  log1p(age) ~ has_disease + dataset,
  data = df,
  main = "Dataset(병원)별 심장질환 유무에 따른 나이 분포",
  xlab = ".",
  ylab = "Age",
  col = c("skyblue", "salmon"),
  las = 2
)

df %>% group_by(has_disease) %>% summarise(med_age = median(age), .groups = 'drop')
df %>% group_by(has_disease) %>% summarise(avg_age = mean(age), .groups = 'drop')

hedges_g(age ~ has_disease, data = df_C)
hedges_g(age ~ has_disease, data = df_H)
hedges_g(age ~ has_disease, data = df_S)
hedges_g(age ~ has_disease, data = df_V)
# 심장질환 환자의 나이대가 모든 병원을 통틀어 더 높은 경향이 있음
# 예를 들어, cleveland 병원 기준, 질환환자의 연령대가 약 6세 높은 편 (중간값 비교)
# cleveland, hungary, VA long beach 병원 기준 효과크기가 0.5 안팎으로, 나이에 따른 질환 여부 차이가 크지는 않음





# 병원 별 성별의 따른 심장질환 여부 비율
prop.table(table(df_C$sex, df_C$has_disease), margin = 1)
prop.table(table(df_H$sex, df_H$has_disease), margin = 1)
prop.table(table(df_S$sex, df_S$has_disease), margin = 1)
prop.table(table(df_V$sex, df_V$has_disease), margin = 1)

table(df_C$sex, df_C$has_disease)
table(df_H$sex, df_H$has_disease) 
table(df_S$sex, df_S$has_disease) # 여성표본이 10명 
table(df_V$sex, df_V$has_disease) # 여성표본이 6명 
# switzerland와 va long beach 병원 여성 표본은 총합 16명으로 매우 낮음 -> 대부분 남성 환자
# cleveland 병원 기준, 여성 심장 질환환자가 여성 전체 약 26%, 남성 심장 질환환자가 남성 전체 약 55%
# hungary 병원 기준, 여성 심장 질환환자가 여성 전체 약 15%, 남성 심장 질환환자가 남성 전체 약 44%
# 남성 중에 비교적 심장 질환환자가 더 많은 경향이 있음




# 병원 별 흉통 증상의 따른 심장질환 여부 비율
prop.table(table(df_C$cp, df_C$has_disease), margin = 1)
prop.table(table(df_H$cp, df_H$has_disease), margin = 1)
prop.table(table(df_S$cp, df_S$has_disease), margin = 1)
prop.table(table(df_V$cp, df_V$has_disease), margin = 1)

table(df_C$cp, df_C$has_disease) 
table(df_H$cp, df_H$has_disease)
table(df_S$cp, df_S$has_disease)
table(df_V$cp, df_V$has_disease)
# 대부분 병원에서 typical angina (전형 협심증) 증세가 많지 않음 -> 모든 병원 통틀어 최대 23명
# 모든 병원 통틀어 가장 두드러지는 흉통 증상은 asymptomatic (무증상) -> 모든 병원 통틀어 최소 무증상 비율을 가진 hungary 병원 기준: 무증상 환자가 전체 42%

# 특히 switzerland와 Va long beach는 무증상 샘플이 98명 (123명), 131명 (200명)로 대다수이기 때문에 비교 불가
# 그나마 샘플 수가 많은 Cleveland, Hungary 지역에서 typical angina (모두 샘플 20개 이하)를 제외하고 비교할 경우:
# Cleveland는 전체 asymptomatic (무증상) 환자의 약 73%가 심장질환 환자, 18%가 atypical angina (비전형 협심증), 21%가 다른 이유 (non-anginal)
# Hungary는 전체 asymptomatic 환자의 약 67%가 심장질환 환자, atypical angina 약 8%, non-anginal 약 20.4% 
# 즉, 흉통 증상이 무증상으로 라벨될 경우 심장질환일 가능성을 매우 의심





# trestbps (안정 혈압)
df_compare <- df %>% filter(trestbps > 0)

boxplot(
  log1p(trestbps) ~ has_disease + dataset,
  data = df_compare,
  xlab = ".",
  ylab = "log(trestbps)",
  col = c("skyblue", "salmon"),
  las = 2
)

hedges_g(trestbps ~ has_disease, data = df_C)
hedges_g(trestbps ~ has_disease, data = df_H)
hedges_g(trestbps ~ has_disease, data = df_S)
hedges_g(trestbps ~ has_disease, data = df_V)
df %>% group_by(has_disease) %>% summarise(avg_trestbps = mean(trestbps, na.rm = TRUE),.groups = 'drop')
# 병원별 효과 크기 평균 0.275로, 질환 환자와 정상 간 크지 않은 혈압 차이가 있음
# 혈압이 높다고 해서 심장질환 신호가 강한 것은 아니므로 확정 단계까지는 아니나, 다른 검사가 필요할 수 있음




# chol (콜레스테롤) 
df_without_S <- df %>% filter(dataset %in% c('Cleveland', 'Hungary', 'VA Long Beach'))
summary(df_without_S[num_cols])

boxplot(
  chol ~ has_disease + dataset,
  data = df_without_S,
  xlab = ".",
  ylab = "log_chol",
  col = c("skyblue", "salmon"),
  las = 2
)

hedges_g(trestbps ~ has_disease, data = df_C)
hedges_g(trestbps ~ has_disease, data = df_H)
hedges_g(trestbps ~ has_disease, data = df_V)
# 병원 별 효과크기 평균 0.273. 
# 심장 질환 환자의 콜레스테롤이 미세하게 높을 수 있으나, 다른 검사와 비교가 필요함





# fbs (공복 혈당 >= 120, 당뇨 proxy)
table(df_C$fbs, df_C$has_disease) # 당뇨 의심 환자 45명 
table(df_H$fbs, df_H$has_disease) # 당뇨 의심 환자 20명 
table(df_S$fbs, df_S$has_disease) # 당뇨 의심 환자 5명 
table(df_V$fbs, df_V$has_disease) # 당뇨 의심 환자 68명 -> 최대

prop.table(table(df_C$fbs, df_C$has_disease), margin = 1)
prop.table(table(df_H$fbs, df_H$has_disease), margin = 1)
prop.table(table(df_V$fbs, df_V$has_disease), margin = 1) 

cramers_v(table(df_C$fbs, df_C$has_disease))
cramers_v(table(df_H$fbs, df_H$has_disease))
cramers_v(table(df_V$fbs, df_V$has_disease))
# VA long Beach 지역 병원 당뇨 의심 환자 비율이 전체 환자 (200명) 대비 35%
# cleveland 14.8%
# hungary 7% 

# cleverland 병원 기준 당뇨를 가진 환자 중에서 질환 환자가 48%, 당뇨를 가지지 않은 환자중에서 질환 환자가 45%
# hungary 병원 기준 당뇨를 가진 환자 중에서 질환 환자가 65%, 당뇨를 가지지 않은 환자중에서 질환 환자가 34%
# va long beach 병원 기준 당뇨를 가진 환자 중에서 질환 환자가 79%, 당뇨를 가지지 않은 환자중에서 질환 환자가 74%
# 모든 병원 통틀어 연관성 크기 (cramer_v) 평균이 0.07 -> 당뇨와 심장 질환간 연관성은 희박




# restecg (안정시 심전도 결과)
table(df_C$restecg, df_C$has_disease) # 심근허혈 증상이 적음 (전체 4명)
table(df_H$restecg, df_H$has_disease) # 장기 고혈압 / 심장 과부하가 적음 (전체 5명)
table(df_S$restecg, df_S$has_disease) # 장기 고혈압 / 심장 과부하가 적음 (전체 7명)
table(df_V$restecg, df_V$has_disease)

prop.table(table(df_C$restecg, df_C$has_disease)) # 정상이 약 50%, 장기 고혈압 / 심장 과부하가 49%
prop.table(table(df_H$restecg, df_H$has_disease)) # 정상이 약 80%, 심근허혈이 약 18%
prop.table(table(df_S$restecg, df_S$has_disease)) # 정상이 약 70%, 심근허혈이 약 25% 
prop.table(table(df_V$restecg, df_V$has_disease)) # 정상이 약 40%, 심근허혈이 약 46%

prop.table(table(df_C$restecg, df_C$has_disease), margin = 1) 
prop.table(table(df_H$restecg, df_H$has_disease), margin = 1)  
prop.table(table(df_S$restecg, df_S$has_disease), margin = 1)
prop.table(table(df_V$restecg, df_V$has_disease), margin = 1) 

cramers_v(table(df_C$fbs, df_C$has_disease))
cramers_v(table(df_H$fbs, df_H$has_disease))
cramers_v(table(df_S$fbs, df_S$has_disease))
cramers_v(table(df_V$fbs, df_V$has_disease))
# va long beach을 제외하고 모든 병원 통틀어 심전도 결과 = 정상 (restecg = normal)으로 분류된 환자가 가장 많음
# cleveland 병원에서 심전도 = st-t abnormality는 샘플 부족 -> 역설적으로, 심전도 결과: 심근 허혈로 판별된 환자가 적음
# hungary 병원에서 심전도 = lv hypertrophy는 샘플 부족 -> 심전도 결과: 좌심실 비대 / 심장 과부화로 판별된 환자가 적음
# switzerland 병원에서 심전도 = lv hypertrophy는 샘플 부족 -> 심전도 결과: 좌심실 비대 / 심장 과부화로 판별된 환자가 적음

# cleveland 병원에서 정상 환자 중 심장 질환 환자가 약 37%, 좌심실 비대 상태인 환자 (lv hypertrophy) 중에서 심장 질환 환자가 약 54%
# hungary 병원에서 정상 환자 중 심장 질환 환자가 약 36%, 심근허혈 환자 (st-t abnormality) 중에서 심장 질환 환자가 약 37% 
# switzerland 병원에서 정상 환자 중 심장 질환 환자가 약 94%, 심근허혈 환자 (st-t abnormality) 중에서 심장 질환 환자가 약 93% (다만, switzerland는 123명 중에서 8명을 제외한 모두가 심장질환을 가지고 있다는 점을 유의)
# va long beach 병원에서 정상 환자 중 심장 질환 환자가 약 78%, 심근허혈 환자 (st-t abnormality) 중에서 심장 질환 환자가 약 73%, 좌심실 비대 상태인 환자 (lv hypertrophy) 중에서 심장 질환 환자가 약 70% (switzerland와 마찬가지로 대부분 환자가 심장질환 환자임을 유의)
# 상대적으로 질환 환자와 정상간 비율이 균등한 cleveland와 hungary병원의 패턴을 확인 했을 때, **질환이 없는 환자의 비율이 질환이 있는 환자의 비율과, 심전도 결과 진단에 따른 차이가 크지 않다**


# thalch (운동부하 심박수)
boxplot(
  log1p(thalch) ~ has_disease + dataset,
  data = df,
  xlab = ".",
  ylab = "log_thalch",
  col = c("skyblue", "salmon"),
  las = 2
)

table(df_S$has_disease)
table(df_V$has_disease)
hedges_g(thalch ~ has_disease, data = df_C)
hedges_g(thalch ~ has_disease, data = df_H)
hedges_g(thalch ~ has_disease, data = df_S)
hedges_g(thalch ~ has_disease, data = df_V)
df %>% group_by(has_disease) %>% summarise(avg_thalch = mean(thalch, na.rm = TRUE),.groups = 'drop')

mean(df_S$thalch, na.rm = TRUE) # 대부분 질환환자인 switzerland 출신 환자의 심박수 평균은 121.6 (중간값 121)
mean(df_C$thalch[df_C$has_disease == 1], na.rm = TRUE) # cleveland 출신 심장 질환 환자의 심박수 평균은 139.25 (중간값은 142)
mean(df_H$thalch[df_H$has_disease == 1], na.rm = TRUE) # hungary 출신 심장 질환 환자의 심박수 평균은 128.76 (중간값은 129)
mean(df_V$thalch[df_V$has_disease == 1], na.rm = TRUE) # va long beach 122.2 

# cleveland, hungary, switzerland 병원에 심장 질환을 가지는 환자들은, 심장 질환이 없는 환자와 심박수 차이가 큰 경향이 있다. (0.92, 0.72, 0.62) 
# 반면, va long beach 병원 출신 환자들은, 심장 질환 여부에 상관없이 심박수 분포가 비슷한 경향이 있으며 차이가 미세하다. 




# exang (운동 유발 협심증 여부)
table(df_C$exang) 
table(df_H$exang)
table(df_S$exang) 
table(df_V$exang) # 운동 유발 협심증 증세 없는 사람 보다 있는 사람이 더 많은 유일한 병원 데이터
  
prop.table(table(df_C$exang, df_C$has_disease), margin = 1) 
prop.table(table(df_H$exang, df_H$has_disease), margin = 1)
prop.table(table(df_S$exang, df_S$has_disease), margin = 1) 
prop.table(table(df_V$exang, df_V$has_disease), margin = 1)
cramers_v(table(df_C$exang, df_C$has_disease))
cramers_v(table(df_H$exang, df_H$has_disease))
# 데이터 대부분이 심장질환 환자인 switzerland와 va long beach 데이터를 제외하고,
# cleveland와 hungary 병원 기준, 운동 유발 협심증이 양성인 환자들 중 실제로 심장 질환 보유 환자 비율은 70% 이상 
# cleveland와 hungary 병원 기준, 심장 질환 여부와 운동 유발 협심증 여부간 연관성 정도는 하~중 [0.405~1]



 

# oldpeak (안정 ST 하강 수치)
boxplot(
  oldpeak ~ has_disease + dataset,
  data = df,
  xlab = ".",
  ylab = "oldpeak",
  col = c("skyblue", "salmon"),
  las = 2
)

ks.test(oldpeak ~ has_disease, data = df_C)
ks.test(oldpeak ~ has_disease, data = df_H)
ks.test(oldpeak ~ has_disease, data = df_S)
ks.test(oldpeak ~ has_disease, data = df_V)

hedges_g(oldpeak ~ has_disease, data = df_C)
hedges_g(oldpeak ~ has_disease, data = df_H)
hedges_g(oldpeak ~ has_disease, data = df_V)
df %>% group_by(has_disease) %>% summarise(avg_oldpeak = mean(oldpeak, na.rm = TRUE),.groups = 'drop')
# cleveland 기준, 질환 환자와 정상 환자간 '운동을 했을 때, 안정을 취할 때 보다 얼마나 ST분절이 하강 하였는지'에 대한 효과크기가 0.94
# hungary 기준, 1.34
# va long beach 기준, 0.68
# 즉, Switzerland를 제외한 모든 병원 통틀어, 심장 질환 환자와 정상 환자간 '운동 할 때 떨어지는 ST분절 하강 값'에 차이가 눈에 띄게 큰 편




# slope (운동 최대 부하 시 ST 분절 기울기)
table(df_C$slope) # downsloping (하향)은 오직 12명
table(df_H$slope) # downsloping (하향)은 단 한명 
table(df_S$slope) 
table(df_V$slope)
prop.table(table(df_C$slope, df_C$has_disease), margin = 1) 
prop.table(table(df_H$slope, df_H$has_disease), margin = 1)
prop.table(table(df_S$slope, df_S$has_disease), margin = 1) 
prop.table(table(df_V$slope, df_V$has_disease), margin = 1)
# switzerland와 va long beach 병원에 경우 심장 질환환자가 정상에 비해 훨씬 많으며, slope 방향에 상관없이 대부분의 환자가 질환을 가지고 있음. 즉, slope 방향에 대한 차이가 없음
# 반면, cleveland와 hungary 병원 환자들은 다름. cleveland 병원은 upsloping (상향) 결과를 보여준 환자 중 실제 질환환자는 약 25%, 반면 downsloping(하향) 결과 환자는 약 57%, flat(중립)은 65%
# hungary병원은 upsloping (상향) 결과를 보여준 환자 중 실제 질환환자는 아예 없었으며, flat 결과 환자는 79%가 실제 질환 환자
# 심전도 그래프에서 심장이 한 번 뛸 때 나타나는 그래프의 파형은 P파-QRS파-T파 순으로 나오는데, QRS파가 끝나고 T파가 시작되기 직전의 평평한 구간을 ST 분절이라고 호칭할 때, 이 구간이 downsloping (하향) 하면 심근허혈 유력, flat (평평)을 유지 한다면 심근허혈 의심이다.
# 따라서, cleveland와 hungary 병원에서 보여주는 질환 패턴은, 이 도메인 지식을 그대로 따라간다. 

# ca (관상동맥 이상 개수) 
# cleveland 기준 (이 병원만 결측치가 없음)
boxplot(oldpeak ~ has_disease, data = df_C, col = c("skyblue", "salmon"))
var.test(oldpeak ~ has_disease, data = df_C)
hedges_g(oldpeak ~ has_disease, data = df_C)
df %>% group_by(has_disease) %>% summarise(avg_ca = mean(ca, na.rm = TRUE), .groups = 'drop')
# cleveland 병원 기준, 질환환자와 정상 환자간 관상 동맥 개수 차이가 크다. (효과크기 0.94)



# thal (탈륨 관류 검사 결과)
# cleveland 기준
table(df_C$thal)
prop.table(table(df_C$thal, df_C$has_disease), margin = 1)
cramers_v(table(df_C$thal, df_C$has_disease))
# 탈륨 관류 검사 재정의: 방사성 물질(탈륨)을 혈관에 주입한 뒤 심장 근육 곳곳에 혈액(=탈륨)이 얼마나 잘 도달하는지를 영상으로 찍는 검사. 
# 심장 근육에 혈류가 정상(normal)인지, 과거 손상으로 영구 결손(fixed defect)인지, 현재 진행 중인 허혈로 일시적 결손(reversible defect)인지를 나타냄.
# cleveland 병원 기준, 확실히 과거 손상으로 인한 혈관 영구 결손과 진행 중인 허혈로 인한 일시적 혈관 결손 환자 중에서 실제 질환 환자가 많이 추출됨. (fixed defect 안에서 질환환자: 67%,  reversable defect 안에서 질환환자: 76%)
# 탈륨 관류 검사 결과와 실제 질환 여부의 연관성 크기는 중간 (0.52) 