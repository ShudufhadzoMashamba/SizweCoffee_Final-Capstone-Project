# Sizwe Coffee (Pty) Ltd - Final Capstone Project

**Author:** Shudufhadzo Mashamba
**Date:** December 2026
**Tools Used:** Databricks (SQL), Power BI, Excel, Draw.io, Google Colab

## Project Overview
This repository contains the complete data analysis and venture case for Sizwe Coffee. The objective was to diagnose a 1.7-point drop in gross margin and a severe cash shortage, despite an 8.8% growth in revenue.

## The Core Finding
The management pack uses standard Gross Margin, which makes all sales channels look identical. By building a new metric, **CMASC (Contribution Margin After Selling Costs)**, the analysis reveals that the Wholesale channel is a massive cash drain (due to R12.9M in hidden listing/promo fees and R88.6M in unpaid debtors). The Subscription channel is the hidden gem, yielding a 32.9% true margin compared to Wholesale's 26.5%.

## Repository Structure
*   **`01_ERD/`**: Entity Relationship Diagram and scope notes.
*   **`02_analysis.sql`**: All Databricks SQL queries used for profiling, diagnosis, and the venture case.
*   **`03_analysis.ipynb`**: The analysis notebook.
*   **`04_model.xlsx`**: The financial model containing assumptions, CMASC comparison, and R5M prize model.
*   **`05_pack.pbix`**: Interactive Power BI dashboard.
*   **`06_board_paper.pdf`**: The 4-page board paper proposing the R5M investment.
*   **`07_presentation.pdf`**: The 15-minute presentation slides.
