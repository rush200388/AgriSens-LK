import 'package:flutter/material.dart';

/// Educational, non-chemical crop guidance, not a confirmed diagnosis.
class _Guide {
  final String nameSi, detailEn, detailSi, actionEn, actionSi;
  final String source;
  const _Guide(this.nameSi, this.detailEn, this.detailSi, this.actionEn,
      this.actionSi, this.source);
}

const _guides = <String, _Guide>{
  'healthy': _Guide(
    'නිරෝගී පත්‍රයක් විය හැක',
    'The model did not recognize a supported disease in this image. Some infections can be present before visible symptoms appear.',
    'මෙම රූපයෙන් ආකෘතියට සහාය දක්වන රෝගයක් හඳුනා ගැනීමට නොහැකි විය. සමහර රෝග ලක්ෂණ පෙනීමට පෙර පැවතිය හැක.',
    'Inspect several leaves regularly. Water at the soil level, maintain good airflow and record any new symptoms.',
    'පත්‍ර කිහිපයක් නිතර පරීක්ෂා කරන්න. පසට ජලය ලබා දෙන්න, හොඳ වාතාශ්‍රයක් පවත්වා ගන්න, අලුත් ලක්ෂණ සටහන් කරන්න.',
    'University of Minnesota Extension',
  ),
  'early blight': _Guide(
    'මුල් අංගමාරය (Early blight)',
    'A fungal disease that often starts on older leaves. Brown lesions can develop ring-like patterns and yellow surrounding tissue.',
    'බොහෝ විට පැරණි පත්‍රවලින් ආරම්භ වන දිලීර රෝගයකි. දුඹුරු ලප තුළ වළලු වැනි රටා සහ වටා කහ පැහැයක් ඇති විය හැක.',
    'Inspect older leaves and other plants. Keep foliage dry when watering, improve airflow, and ask an agriculture officer to confirm the cause.',
    'පැරණි පත්‍ර සහ අනෙක් පැළ පරීක්ෂා කරන්න. ජලය දීමේදී පත්‍ර තෙත් වීම අවම කර වාතාශ්‍රය වැඩි කරන්න. හේතුව තහවුරු කිරීමට කෘෂිකර්ම නිලධාරියෙකුගෙන් අසන්න.',
    'University of Minnesota Extension',
  ),
  'late blight': _Guide(
    'පසු අංගමාරය (Late blight)',
    'A potentially fast-spreading disease associated with irregular dark lesions and sometimes pale growth in humid conditions.',
    'ඉක්මනින් පැතිරිය හැකි රෝගයකි. අක්‍රමවත් තද පැහැති ලප සහ තෙත් තත්ත්වයන්හි ලා පැහැති වර්ධනයක් පෙනිය හැක.',
    'Avoid moving suspect plants or wet foliage. Check nearby plants and contact an agriculture officer promptly for suitable management.',
    'සැක සහිත පැළ හෝ තෙත් පත්‍ර වෙනත් තැන්වලට ගෙන යාමෙන් වළකින්න. අවට පැළ පරීක්ෂා කර සුදුසු කළමනාකරණය සඳහා කෘෂිකර්ම නිලධාරියෙකු ඉක්මනින් අමතන්න.',
    'University of Minnesota Extension',
  ),
  'bacterial spot': _Guide(
    'බැක්ටීරියා ලප රෝගය',
    'Small dark spots, sometimes with yellow margins, may appear on leaves. Similar symptoms can occur with fungal diseases.',
    'පත්‍ර මත කහ මායිම් සහිත හෝ රහිත කුඩා තද පැහැති ලප පෙනිය හැක. දිලීර රෝගවලදී ද සමාන ලක්ෂණ ඇති විය හැක.',
    'Avoid splashing water onto foliage and working among wet plants. Clean shared tools and get help confirming the disease.',
    'පත්‍ර මතට ජලය පිටාර වීම සහ තෙත් පැළ අතර වැඩ කිරීම අවම කරන්න. පොදු උපකරණ පිරිසිදු කර රෝගය තහවුරු කරගැනීමට උපදෙස් ලබා ගන්න.',
    'University of Minnesota Extension',
  ),
  'septoria leaf spot': _Guide(
    'සෙප්ටෝරියා පත්‍ර ලප රෝගය',
    'A fungal leaf spot commonly associated with many small circular lesions, pale centres, dark edges and yellowing.',
    'කුඩා වටකුරු ලප ගණනාවක්, ලා පැහැති මධ්‍ය කොටස්, තද මායිම් සහ පත්‍ර කහ වීම සමඟ සම්බන්ධ දිලීර රෝගයකි.',
    'Check lower leaves for additional spots. Water near the soil instead of over foliage, maintain spacing and seek local agriculture guidance.',
    'පහළ පත්‍රවල තවත් ලප තිබේදැයි බලන්න. පත්‍ර මතින් නොව පසට ජලය ලබා දෙන්න, පැළ අතර පරතරය පවත්වා ගන්න, කෘෂිකර්ම උපදෙස් ලබා ගන්න.',
    'University of Minnesota Extension / Penn State Extension',
  ),
  'leaf mold': _Guide(
    'පත්‍ර පුස් රෝගය (Leaf mold)',
    'Leaf mold often produces pale yellow patches above and olive-coloured fungal growth below leaves in humid environments.',
    'ආර්ද්‍රතාව වැඩි පරිසරවල පත්‍ර මුදුනේ ලා කහ පැල්ලම් සහ යටි පැත්තේ ඔලිව් පැහැති දිලීර වර්ධනයක් ඇති විය හැක.',
    'Inspect leaf undersides, improve ventilation and avoid prolonged leaf moisture. Ask an officer to verify the symptoms.',
    'පත්‍ර යටි පැත්ත පරීක්ෂා කරන්න, වාතාශ්‍රය වැඩි කරන්න, දිගු වේලාවක් පත්‍ර තෙත්ව තිබීම අවම කරන්න. නිලධාරියෙකුගෙන් ලක්ෂණ තහවුරු කරගන්න.',
    'University of Minnesota Extension',
  ),
  'target spot': _Guide(
    'ඉලක්ක හැඩැති ලප රෝගය (Target spot)',
    'This fungal disease can cause brown lesions and leaf loss. Its symptoms may resemble early blight or other leaf spots.',
    'මෙම දිලීර රෝගය දුඹුරු ලප සහ පත්‍ර වැටීමට හේතු විය හැක. මුල් අංගමාරයට හෝ වෙනත් පත්‍ර ලප රෝගවලට සමාන විය හැක.',
    'Inspect foliage inside the plant as well as the outer leaves. Maintain airflow and request a verified diagnosis.',
    'පිටත පත්‍ර පමණක් නොව පැළයේ ඇතුළත පත්‍ර ද පරීක්ෂා කරන්න. වාතාශ්‍රය පවත්වා ගෙන රෝගය තහවුරු කරගන්න.',
    'University of Florida IFAS Extension',
  ),
  'spider mite damage': _Guide(
    'මකුළු මයිටා හානි',
    'Spider mite feeding can cause fine yellow or pale speckles, discolouration and sometimes thin webbing. This is pest damage, not a fungal disease.',
    'මකුළු මයිටාවන්ගේ ආහාර ගැනීම නිසා කුඩා කහ හෝ ලා පැහැති තිත්, වර්ණ වෙනස් වීම සහ සමහර විට සිහින් දැල් පෙනිය හැක. මෙය පළිබෝධ හානියකි.',
    'Look at leaf undersides for tiny mites and webbing. Monitor nearby plants and avoid plant water stress. Ask an officer for appropriate control options.',
    'පත්‍ර යටි පැත්තේ කුඩා මයිටාවන් සහ දැල් තිබේද බලන්න. අවට පැළ නිරීක්ෂණය කර ජල හිඟය වළක්වන්න. සුදුසු පාලන ක්‍රම සඳහා නිලධාරියෙකුගෙන් උපදෙස් ලබා ගන්න.',
    'UC Integrated Pest Management / University of Minnesota Extension',
  ),
  'yellow leaf curl virus': _Guide(
    'කහ පැහැති පත්‍ර හැකිළීමේ වෛරසය',
    'A virus associated with upward leaf curling, yellowing and reduced growth. Whiteflies can spread this virus.',
    'පත්‍ර ඉහළට හැකිළීම, කහ වීම සහ වර්ධනය අඩුවීම සමඟ සම්බන්ධ වෛරසයකි. සුදු මැස්සන් හරහා පැතිරිය හැක.',
    'Inspect new growth and nearby plants for symptoms and whiteflies. Avoid moving suspect seedlings and consult an agriculture officer.',
    'අලුත් පත්‍ර සහ අවට පැළවල ලක්ෂණ හා සුදු මැස්සන් පරීක්ෂා කරන්න. සැක සහිත පැළ වෙනත් තැන්වලට ගෙන යාමෙන් වළකින්න. කෘෂිකර්ම නිලධාරියෙකු අමතන්න.',
    'UC Integrated Pest Management',
  ),
  'mosaic virus': _Guide(
    'මොසෙයික් වෛරස් රෝගය',
    'Mosaic virus can cause mottled light and dark green areas, distortion and reduced plant vigour. Similar symptoms can have other causes.',
    'මොසෙයික් වෛරසය හේතුවෙන් ලා සහ තද කොළ පැහැති මිශ්‍ර රටා, පත්‍ර විකෘති වීම සහ පැළයේ වර්ධනය අඩුවීම ඇති විය හැක.',
    'Avoid sharing unclean tools between plants and avoid moving suspect seedlings. Wash hands after handling and seek confirmation from an officer.',
    'පිරිසිදු නොකළ උපකරණ පැළ අතර භාවිත නොකරන්න. සැක සහිත පැළ ගෙන යාමෙන් වළකින්න. පැළ හැසිරවීමෙන් පසු අත් සෝදා නිලධාරියෙකුගෙන් තහවුරු කරගන්න.',
    'UC Integrated Pest Management',
  ),
};

const _multiGuides = <String, _Guide>{
  'healthy': _Guide(
    'නිරෝගී පත්‍රයක් විය හැක',
    'The image resembles the healthy class, but a photo cannot rule out early infection or other stress.',
    'මෙම රූපය නිරෝගී පත්‍ර කාණ්ඩයට සමානයි. එහෙත් මුල් රෝග තත්ත්වයක් හෝ වෙනත් ආතතියක් බැහැර කළ නොහැක.',
    'Inspect several plants regularly, record changes and follow crop-specific water and nutrient advice from your agriculture officer.',
    'පැළ කිහිපයක් නිතර පරීක්ෂා කර වෙනස්කම් සටහන් කරන්න. බෝගයට සුදුසු ජල හා පෝෂණ උපදෙස් කෘෂිකර්ම නිලධාරියාගෙන් ලබා ගන්න.',
    'Educational monitoring guidance',
  ),
  'rice:bacterial leaf blight': _Guide(
    'වී බැක්ටීරියා පත්‍ර අංගමාරය',
    'Yellowing and drying may extend down the leaf from its tip or edge. Other causes of leaf drying can look similar.',
    'පත්‍ර අග හෝ දාරයෙන් ආරම්භ වන කහ වීම සහ වියළීම පහළට පැතිරිය හැක. වෙනත් හේතු ද සමානව පෙනිය හැක.',
    'Inspect several affected and nearby plants, record their locations and seek prompt confirmation from an agriculture officer.',
    'හානි වූ හා අවට පැළ කිහිපයක් පරීක්ෂා කර ඒවායේ ස්ථාන සටහන් කරන්න. නිලධාරියෙකුගෙන් ඉක්මනින් තහවුරු කරගන්න.',
    'IRRI / PhilRice Rice Bacterial Blight factsheet',
  ),
  'rice:brown spot': _Guide(
    'වී දුඹුරු ලප රෝගය',
    'Rounded brown patches, sometimes with a pale centre, may resemble other rice leaf diseases.',
    'සමහර විට ලා පැහැති මධ්‍යයක් සහිත වටකුරු දුඹුරු ලප වෙනත් වී පත්‍ර රෝගවලට සමාන විය හැක.',
    'Check the shape of spots and crop nutrition history. Request soil and disease assessment before changing fertilizer or treatment.',
    'ලපවල හැඩය හා බෝග පෝෂණ ඉතිහාසය පරීක්ෂා කරන්න. පොහොර හෝ ප්‍රතිකාර වෙනස් කිරීමට පෙර පස සහ රෝගය පරීක්ෂා කරවන්න.',
    'IRRI Rice Knowledge Bank',
  ),
  'rice:leaf blast': _Guide(
    'වී පත්‍ර බ්ලාස්ට් රෝගය',
    'Elongated lesions with tapered ends and a lighter middle can indicate blast, but brown spot can be confused with it.',
    'අග දෙක සිහින් වූ දිගටි ලප සහ ලා පැහැති මධ්‍යයක් බ්ලාස්ට් රෝගයට සම්බන්ධ විය හැක. දුඹුරු ලප සමඟ වරදවා හඳුනාගත හැක.',
    'Check multiple leaves and crop growth stage. Ask an officer to confirm promptly, especially when symptoms are spreading.',
    'පත්‍ර කිහිපයක් හා බෝග වර්ධන අවධිය පරීක්ෂා කරන්න. ලක්ෂණ පැතිරෙන්නේ නම් ඉක්මනින් නිලධාරියෙකුගෙන් තහවුරු කරගන්න.',
    'IRRI Rice Knowledge Bank',
  ),
  'rice:leaf scald': _Guide(
    'වී පත්‍ර පිළිස්සීම (Leaf scald)',
    'Discoloured bands may begin near leaf tips or edges, with alternating lighter and darker brown areas.',
    'පත්‍ර අග හෝ දාර අසලින් ආරම්භ වන ලා හා තද දුඹුරු පැහැති තීරු පෙනිය හැක.',
    'Photograph the pattern and check mature leaves. Ask an officer about seed health and appropriate crop management.',
    'ලප රටාව ඡායාරූප ගත කර පරිණත පත්‍ර පරීක්ෂා කරන්න. බීජ සෞඛ්‍යය හා සුදුසු බෝග කළමනාකරණය ගැන නිලධාරියෙකුගෙන් අසන්න.',
    'Sri Lanka Department of Agriculture / RRDI',
  ),
  'rice:narrow brown spot': _Guide(
    'වී පටු දුඹුරු පත්‍ර ලප',
    'Narrow dark markings often run along leaf veins and can become more severe as plants mature.',
    'පත්‍ර නාරටි දිගේ පටු තද දුඹුරු සලකුණු පෙනිය හැකි අතර පැළ පරිණත වන විට වැඩි විය හැක.',
    'Record the growth stage, distribution of affected plants and nutrition history. Seek confirmation from an officer.',
    'වර්ධන අවධිය, හානි වූ පැළවල ව්‍යාප්තිය සහ පෝෂණ ඉතිහාසය සටහන් කරන්න. නිලධාරියෙකුගෙන් තහවුරු කරගන්න.',
    'Sri Lanka Department of Agriculture / RRDI',
  ),
  'chilli:cercospora leaf spot': _Guide(
    'මිරිස් සර්කොස්පෝරා පත්‍ර ලප',
    'Fungal lesions may have a light interior and dark rim, and extensive spotting can lead to leaf loss.',
    'දිලීර ලපවල ලා පැහැති මධ්‍යයක් හා තද මායිමක් පෙනිය හැක. ලප වැඩි වීමෙන් පත්‍ර වැටිය හැක.',
    'Check other leaves and stems, avoid unnecessary leaf wetting and consult an officer before treatment.',
    'අනෙක් පත්‍ර හා කඳ පරීක්ෂා කරන්න. අනවශ්‍ය ලෙස පත්‍ර තෙත් කිරීම අවම කර ප්‍රතිකාරයට පෙර නිලධාරියෙකුගෙන් අසන්න.',
    'NC State Extension',
  ),
  'chilli:mite or thrips damage': _Guide(
    'මයිටා හෝ ත්‍රිප්ස් පළිබෝධ හානි',
    'Feeding by these small pests can distort or discolour leaves. The model cannot distinguish the specific pest species.',
    'මෙම කුඩා පළිබෝධයන්ගේ හානි නිසා පත්‍ර හැකිළීම හෝ වර්ණ වෙනස් වීම ඇති විය හැක. නිශ්චිත විශේෂය ආකෘතියෙන් වෙන් කළ නොහැක.',
    'Inspect leaf undersides and young growth using a magnifier if available. Ask an officer to identify the pest.',
    'හැකි නම් විශාලන කාචයකින් පත්‍ර යටි පැත්ත හා අලුත් පත්‍ර පරීක්ෂා කරන්න. පළිබෝධයා හඳුනා ගැනීමට නිලධාරියෙකුගෙන් අසන්න.',
    'University of California IPM',
  ),
  'chilli:possible nutrient deficiency': _Guide(
    'පෝෂක ඌනතාවයක් විය හැක',
    'Leaf discolouration can reflect nutrition, root stress, water problems or disease. This label does not identify a missing nutrient.',
    'පත්‍ර වර්ණ වෙනස් වීම පෝෂණය, මුල්වල ආතතිය, ජල ගැටලු හෝ රෝග නිසා ඇති විය හැක. අඩු පෝෂකය මෙයින් හඳුනා ගත නොහැක.',
    'Record irrigation and fertilizer history. Get soil or plant testing advice before adding more fertilizer.',
    'ජල සැපයුම හා පොහොර ඉතිහාසය සටහන් කරන්න. තවත් පොහොර යෙදීමට පෙර පස හෝ පැළ පරීක්ෂා කරවීමට උපදෙස් ලබා ගන්න.',
    'University of California IPM',
  ),
  'chilli:powdery mildew': _Guide(
    'මිරිස් පිටි පුස් රෝගය',
    'Pale or powder-like fungal growth may occur on leaf surfaces, with yellow or brown areas and leaf curling.',
    'පත්‍ර මතුපිට ලා පැහැති පිටි වැනි දිලීර වර්ධනය, කහ හෝ දුඹුරු පැල්ලම් සහ පත්‍ර හැකිළීම පෙනිය හැක.',
    'Inspect both leaf surfaces and nearby plants. Record spreading symptoms and request an officer review.',
    'පත්‍ර දෙපස හා අවට පැළ පරීක්ෂා කරන්න. ලක්ෂණ පැතිරීම සටහන් කර නිලධාරියෙකුගේ සමාලෝචනය ලබා ගන්න.',
    'University of California IPM',
  ),
};

class DiseaseGuidancePanel extends StatelessWidget {
  final String label, fallback, crop;
  final bool sinhala, demo;
  const DiseaseGuidancePanel({
    super.key, this.crop = 'Tomato', required this.label, required this.sinhala,
    required this.fallback, required this.demo,
  });
  String tr(String en, String si) => sinhala ? si : en;
  @override
  Widget build(BuildContext context) {
    final key = label.toLowerCase().replaceAll('_', ' ').trim();
    final cropKey=crop.trim().toLowerCase();
    final guide = cropKey=='tomato' ? _guides[key]
      : key=='healthy' ? _multiGuides['healthy']
      : cropKey=='potato' ? _guides[key]
      : _multiGuides['$cropKey:$key'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (demo)
          Text(tr('This is a simulated result. Upload a real leaf of the selected crop and enable AI mode for research predictions.',
            'මෙය ආදර්ශ ප්‍රතිඵලයකි. පර්යේෂණාත්මක අනාවැකි සඳහා තෝරාගත් බෝගයේ සැබෑ පත්‍රයක් එක් කර AI මාදිලිය සක්‍රිය කරන්න.'))
        else if (guide == null) ...[
          Text(tr('The model cannot confidently identify this image.',
            'මෙම රූපය පිළිබඳ විශ්වාසයෙන් හඳුනාගැනීමක් කළ නොහැක.'), style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(tr('Take a clear, well-lit photo of a leaf of the selected crop, including both sides if possible. Check other leaves and request officer review. Do not choose a treatment based on this uncertain result.',
            'හොඳ ආලෝකයක් සහිත තෝරාගත් බෝගයේ එක් පත්‍රයක පැහැදිලි ඡායාරූපයක් ගන්න. හැකි නම් දෙපසම ඡායාරූප ගන්න. අනෙක් පත්‍ර පරීක්ෂා කර නිලධාරියෙකුගේ සමාලෝචනය ලබා ගන්න. මෙම අවිනිශ්චිත ප්‍රතිඵලය මත පමණක් ප්‍රතිකාර තෝරා නොගන්න.')),
        ] else ...[
          if (sinhala) Text(guide.nameSi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          Text(tr('Possible condition', 'විය හැකි තත්ත්වය'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(sinhala ? guide.detailSi : guide.detailEn),
          const SizedBox(height: 14),
          Text(tr('Suggested next steps', 'යෝජිත ඊළඟ පියවර'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(sinhala ? guide.actionSi : guide.actionEn),
          const SizedBox(height: 10),
          Text(tr('Educational source: ', 'අධ්‍යයන මූලාශ්‍රය: ') + guide.source,
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
        if (!demo && fallback.trim().isNotEmpty && !sinhala) ...[
          const SizedBox(height: 14),
          const Text('General officer guidance', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(fallback),
        ],
        const SizedBox(height: 12),
        Text(tr('Confirm with an agriculture officer before choosing treatment.',
          'ප්‍රතිකාරයක් තෝරා ගැනීමට පෙර කෘෂිකර්ම නිලධාරියෙකුගෙන් තහවුරු කරගන්න.'),
          style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
