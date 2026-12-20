# Social Familiarity and Reinforcement Value

This study examined how partner familiarity and the duration of social interaction affected female rats’ demand for access to a cagemate or a non-cagemate.

Schulingkamp, R., Wan, H., & Hackenberg, T. D. (2023). [Social familiarity and reinforcement value: A behavioral-economic analysis of demand for social interaction with cagemate and non-cagemate female rats](https://doi.org/10.3389/fpsyg.2023.1158365). *Frontiers in Psychology, 14*, 1158365.

[Supplementary data](https://pmc-oa-opendata.s3.amazonaws.com/PMC10213623.1/Table_1.docx) · [Figures](Figures/) · [Presentation](Presentation/SQAB%202023/)

## Analysis

The [R script](Analysis/Analysis.R) fits zero-bounded exponential demand curves and compares demand parameters across familiarity conditions and interaction durations.

Install `minpack.lm` and `xml2`. Save the supplementary file as `Table_1.docx` in `Analysis/` and run this command from the project folder.

```sh
Rscript Analysis/Analysis.R
```

[R package versions](renv.lock) · The [MIT license](LICENSE) applies to the code.
