# UPI Payment Failure Intelligence

## Project Overview
An end-to-end data analytics project that analyses UPI payment failures, retry behaviour and potential payment recovery opportunities using synthetic transaction data.

## Tools & Technologies
- **Python:** Synthetic dataset generation and preprocessing
- **SQL (DuckDB):** Transaction analysis and business insights
- **Power BI:** Interactive dashboard development
- **DAX:** KPI calculations and estimated recovery analysis

## Dataset
- 507,582 total transaction attempts
- 500,000 original transactions
- 7,582 retry transactions
- 10 columns, including transaction ID, timestamp, amount, bank, UPI app, status and failure reason

*Note: This is a synthetic dataset and does not contain actual banking transaction records.*

## Key Analysis
- Overall transaction success and failure rates
- Bank-wise and UPI app-wise failure analysis
- Hour-wise transaction failure trends
- Amount-range failure analysis
- Failure reason analysis
- Retry success rate
- Unrecovered payment value
- Estimated recovery by failure reason

## Key Findings
- Overall failure rate: **4.56%**
- Retry success rate: **57.93%**
- Kotak recorded the highest bank-wise failure rate at approximately **5.16%**.
- Estimated potential recovery: **₹12.37 lakh**
- Bank timeouts offered the largest estimated recovery opportunity.

## Power BI Dashboard
The dashboard contains two pages:
1. **UPI Payment Failure Overview:** Transaction performance, failure patterns and bank/app analysis.
2. **What to Fix First?:** Estimated recovery opportunities and ranked corrective actions.

## Business Recommendations
- Improve bank timeout handling and retry routing.
- Introduce safer retry mechanisms and transaction status checks.
- Improve payment gateway reliability.
- Provide clearer payment-limit information to users.

## Disclaimer
Recovery percentages are illustrative assumptions applied to synthetic data. Estimated recovery is not actual financial recovery or real bank performance.