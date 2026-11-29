# AI dataset sources

The current multicrop training code uses:

- Tomato and Potato: PlantVillage original colour leaves and available leaf grouping metadata. Source: https://github.com/spMohanty/PlantVillage-Dataset ; Mohanty, Hughes and Salathé (2016), https://doi.org/10.3389/fpls.2016.01419.
- Rice: Project-AgML Rice Leaf Disease Classification BD: https://huggingface.co/datasets/Project-AgML/rice_leaf_disease_classification_bd . Consult its original-source citation and licence before redistribution.
- Chilli: Project-AgML COLD raw chilli subset: https://huggingface.co/datasets/Project-AgML/COLD_chili_leaf_disease_classification . Aishwarya and Reddy (2024), https://doi.org/10.1016/j.dib.2024.110524 ; original dataset https://doi.org/10.17632/tf9dtfz9m6.2.

The multicrop classifiers include non-target healthy PlantVillage leaves as examples of Other or unsupported. Original dataset terms apply; no raw images or weights are distributed in this package. The model confidence and rejection rule are not calibrated diagnostic certainty. Preserve actual held-out and independent field results separately.
