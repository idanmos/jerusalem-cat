# חתול ירושלמי: הדרך לאפליקציה ולגרפיקה טובה יותר

מחקר מ-29.12.2026, כמו שנכתב אז. מחירים, גרסאות ורישיונות משתנים, אז לבדוק שוב לפני החלטה. ההמלצות עוד לא אושרו. מצב המשימות: [TASKS.md](../TASKS.md).

## ההמלצה

להשאיר את המשחק הקיים כבסיס אחד לדפדפן, אייפון, אנדרואיד וטאבלט, ולעטוף אותו לאפליקציה עם Capacitor. זו הדרך היחידה מבין אלה שנבדקו ששומרת את כל מה שנבנה. Unity היא תוכנית הגיבוי, אם ניסיון על אייפון רגיל יראה שהמשחק לא מחזיק קצב חלק.

את הריאליזם כדאי לקדם בנפרד, דרך המודלים עצמם. הצעד הראשון הוא חתול ניסיון אחד ב־Meshy.

### נקודות שכדאי לדעת

- **שלד לחיות:** Meshy תומכת רשמית בהולכי על ארבע, כולל אנימציות חתול.
- **תוכנית חינמית:** אפשר להתחבר איתה, אבל היא לא מתאימה לחתול של המשחק. הרישיון דורש קרדיט ליוצר, וסקירה אחת מדווחת שההורדה חסומה.
- **מק:** הוא נוח אבל לא חובה. יש שירותי ענן שבונים את גרסת האייפון.
- **גוגל:** מעבר ל־25 דולר, חשבון אישי חדש חייב מבחן סגור עם 12 בודקים במשך 14 ימים רצופים.
- **Unreal:** מאז דצמבר 2026 יש לו ייצוא לדפדפן, אבל הוא ניסיוני.

## הדרך לאפליקציה

רק העטיפה ו־Unity מכסות היום את כל ארבעת היעדים בצורה נתמכת, ורק העטיפה עושה זאת בלי לכתוב את המשחק מחדש.

| דרך | אייפון, אנדרואיד וטאבלט | דפדפן | מה נשמר מהקיים | תקרת גרפיקה |
| --- | --- | --- | --- | --- |
| עטיפה עם Capacitor | כן, מ־iOS 16 ואנדרואיד 8 ([גרסה 9](https://capacitorjs.com/docs/main/reference/support-policy)) | כן, אותו קוד | הכול | כמו היום בדפדפן |
| Unity 6 | כן | כן, Safari 15 ומעלה ו־Chrome באנדרואיד ([Unity](https://docs.unity.com/en-us/engine/current/manual/platform-specific/webgl/intro/browsercompatibility)) | מודלים, טקסטורות, מפות וסאונד | גבוהה יותר באפליקציה |
| Godot 4 | כן | חלקי: רק WebGL 2, וקיימות בעיות ב־Safari ([תיעוד 4.5](https://docs.godotengine.org/fr/4.5/_sources/tutorials/export/exporting_for_web.rst.txt)) | כמו ב־Unity | בדפדפן מוגבלת למצב התאימות |
| Unreal 5.9 | כן, מ־iOS 17 | ניסיוני, ומ־iOS 27 בלבד ([Epic](https://dev.epicgames.com/documentation/unreal-engine/unreal-engine-5-9-release-notes?lang=en-US)) | כמו ב־Unity | הגבוהה ביותר, והכבדה ביותר |

### ביצועים בעטיפה

- **הקצב מוגבל לכ־60 תמונות בשנייה.** באייפון עם מסך 120Hz, אפליקציה עטופה לא מגיעה ל־120. [הבקשה לשנות זאת](https://bugs.webkit.org/show_bug.cgi?id=294338) עדיין פתוחה אצל WebKit.
- **המערכת עלולה לסגור את מנוע הגרפיקה באמצע משחק.** מפתח שהוציא משחק three.js [מתאר איך זיהה זאת והתאושש](https://raxxo.shop/blogs/lab/shipping-a-three-js-game-to-the-ios-app-store). צריך לבנות אצלנו הגנה דומה.
- **WebGPU:** הוא פעיל ב־Safari מ־iOS 26, אבל לא נמצא אישור ברור שהוא פעיל גם בתוך אפליקציה עטופה. לכן נשארים כרגע עם WebGL.
- **אייפון רגיל ואנדרואיד זול:** לא נמצאו מדידות שאפשר להשליך מהן על המשחק. רק ניסיון על מכשיר יענה.

### חוקי החנויות

- אפל דוחה "אתר ארוז מחדש", לפי [סעיף 4.2](https://developer.apple.com/app-store/review/guidelines/). משחק מלא שכולו בתוך האפליקציה ועובד בלי אינטרנט נמצא במצב טוב בהרבה מאתר עטוף.
- אפל דורשת ש[הליבה של האפליקציה תהיה בתוכה](https://developer.apple.com/news/?id=01212020a), ולא תיטען מאתר. אצלנו המודלים, הסאונד והגופנים כבר מגיעים עם המשחק.
- יש תקדים: משחק three.js בעטיפת Capacitor [אושר בחנות](https://raxxo.shop/blogs/lab/shipping-a-three-js-game-to-the-ios-app-store), אחרי [דחייה על מסך דירוג לא ברור](https://raxxo.shop/blogs/lab/nightmile-is-out-apple-rejected-it-for-a-leaderboard-it-does-not-have).
- רטט ו־Game Center יחזקו את התחושה של אפליקציה אמיתית, אבל אינם ערובה לאישור.
- בגוגל, [מבחן 12 הבודקים](https://support.google.com/googleplay/android-developer/answer/14151465) חל על חשבונות אישיים שנפתחו אחרי 13 בנובמבר 2023.

## מעבר ל־Unity או ל־Unreal

אין המרה אוטומטית של משחק three.js למנוע. החומרים עוברים, והמשחק עצמו נכתב מחדש.

| מה יש היום | מה קורה במעבר |
| --- | --- |
| מודלים שנוצרו ב־Blender | מייצאים ל־GLB או FBX. [החבילה של Unity](https://docs.unity3d.com/Packages/com.unity.cloud.gltfast@6.8/manual/features.html) קוראת GLB עם שלד וחומרים |
| טקסטורות ומוזיקה | עוברות כמעט כמו שהן |
| מפת ירושלים והגבהים | הנתונים עוברים, והקוד שבונה מהם עיר נכתב מחדש |
| ריצה, נתיבים, קפיצה, ריחוף, NPC | נכתבים מחדש, כ־4,500 שורות קוד צפופות |
| תנועת החתול | מחושבת בקוד ולא שמורה כקובץ אנימציה, ולכן נכתבת מחדש |
| פרווה, תאורה ואפקטים | נבנים מחדש בכלים של המנוע |

### חיבורי MCP לקלוד

שני המנועים מציעים היום חיבור רשמי שתומך ב־Claude Code. שניהם עובדים מול מנוע שפתוח במחשב.

| חיבור | מי מאחוריו | מצב | תנאים |
| --- | --- | --- | --- |
| [Unity MCP](https://unity.com/blog/unity-ai-mcp-how-to-get-started) | Unity | בטא פתוחה | Unity 6, וניסיון או מנוי לכלי ה־AI של Unity |
| [MCP for Unity](https://raw.githubusercontent.com/CoplayDev/unity-mcp/HEAD/README.md) | קהילה (CoplayDev) | פעיל, גרסה 10.3 מאוקטובר 2026 | חינם, רישיון MIT |
| [Unreal MCP](https://dev.epicgames.com/documentation/unreal-engine/unreal-mcp-in-unreal-editor) | Epic | ניסיוני | מגיע עם המנוע |
| [MCP for Blender](https://github.com/ahujasid/blender-mcp) | קהילה | פופולרי מאוד | חינם; מריץ קוד במחשב, אז שומרים עבודה לפני שימוש |

אם נגיע לשם, Unity עדיף על Unreal כאן: הדפדפן נתמך בו, והוא קל יותר לטלפון רגיל.

## חתול ריאליסטי יותר

Meshy היא הבחירה לניסיון: יש לה חיבור רשמי לקלוד, שלד להולכי על ארבע ומגוון אנימציות לחתולים. עם זאת, לא נמצאה השוואה אמינה של איכות חתולים בין הכלים, ולכן צריך לראות תוצאה לפני שמחליטים.

|  | Meshy | Tripo | מודל מוכן לקנייה |
| --- | --- | --- | --- |
| חיבור לקלוד | [רשמי](https://docs.meshy.ai/en/api/remote-mcp), בלי התקנה | [רשמי בגרסת אלפא](https://github.com/VAST-AI-Research/tripo-mcp), דורש Blender | לא צריך |
| שלד להולכי על ארבע | [כן](https://docs.meshy.ai/en/api/v2/rigging) | [כן](https://developers.tripo3d.com/en/models/rig) | תלוי במודל |
| אנימציות | [127 לחיות](https://www.meshy.ai/animation-library/quadruped), ובהן ריצת חתול וקפיצת נמר | [הליכה בלבד](https://developers.tripo3d.com/en/docs/animations-retarget) להולכי על ארבע | תלוי במודל |
| מחיר | [Pro ב־20 דולר לחודש](https://help.meshy.ai/en/articles/12062933-meshy-pricing-plans-free-pro-studio-enterprise) | [כ־20 דולר לחודש](https://pasqualepillitteri.it/en/news/7811/tripo-ai-review-3d-model-generator) | [399 דולר](https://www.cgtrader.com/3d-models/animal/mammal/cat-rigged-animated-collection) לחתול ריאליסטי עם פרווה וריצה |
| שימוש מסחרי | בתוכניות בתשלום; [בחינם נדרש קרדיט](https://docs.meshy.ai/en/webapp/pricing) | בתוכניות בתשלום | כן, לפי רישיון המודל |

### מה כבר יש בחתול שלנו

לחתול הנוכחי יש 17,000 משולשים, שלד משלו ושכבות פרווה אמיתיות שזזות ברוח. מודל AI מגיע כמשטח עם תמונה מודבקת, בלי פרווה כזאת. החלפה פשוטה עלולה לכן להיראות פחות טוב.

לכן כדאי לקחת מ־Meshy את צורת הגוף והפנים, לחבר אותה לשלד הקיים ולשמור על הפרווה והתנועה שלנו. צריך גם לצמצם את המודל לכ־17,000 משולשים כדי לא להכביד.

פתוח: עמוד החיבור של Meshy לא מציין אם אפשר ליצור דרכו שלד לחיה, או רק דרך ה־API. זה לא חוסם, כי יש לנו שלד.

## תוכנית מוצעת

1. **חתול ניסיון.** מודל אחד מ־Meshy, מחובר לשלד ולפרווה שלנו, זה לצד זה עם הנוכחי.
2. **סיום 11 המקומות** ומעבר הדיוק (בוצע). הכול נכנס אחר כך לאפליקציה.
3. **אפליקציית ניסיון.** עטיפה עם Capacitor והתקנה על אייפון רגיל, טלפון אנדרואיד וטאבלט.
4. **החלטה לפי מדידה.** אם המשחק מחזיק כ־60 תמונות בשנייה, ממשיכים לחנויות. אם לא, קודם מקלים, ורק אז בונים תחנה אחת ב־Unity להשוואה.
5. **חנויות.** פותחים חשבונות ומתחילים מוקדם את מבחן 12 הבודקים של גוגל.

## עלויות

| פריט | עלות | מתי |
| --- | --- | --- |
| Meshy Pro | 20 דולר לחודש, אפשר לחודש אחד | לניסיון החתול |
| Capacitor | חינם |  |
| [Apple Developer](https://developer.apple.com/programs/whats-included/) | 99 דולר לשנה | לפני הפצה באייפון |
| [Google Play](https://cybernews.com/tech/google-android-developer-verification-backlash/) | 25 דולר, חד־פעמי | לפני הפצה באנדרואיד |
| [בניית אייפון בענן](https://capawesome.io/blog/how-to-build-and-deploy-ios-apps-without-a-mac/) | משתנה לפי השירות | רק אם אין מק |
| [Unity](https://unity.com/products/pricing-updates) | חינם עד 200 אלף דולר הכנסות או מימון בשנה | רק אם עוברים |
| [Unreal](https://gateway.unrealengine.com/en-US/faq) | 5% מעל מיליון דולר הכנסות מהמוצר | רק אם עוברים |

## מה לא אומת

- ביצועי המשחק על אייפון רגיל, אנדרואיד או טאבלט.
- איכות של חתול מ־Meshy או מ־Tripo. לא נוצר מודל במסגרת המחקר.
- חסימת ההורדה בתוכנית החינמית של Meshy. היא מופיעה ב[סקירה אחת](https://blog.technoa5bar.com/2026/12/meshy-7-5-review.html), לא בתיעוד הרשמי.
- מצב הייצוא לדפדפן ב־Godot 4.7. המידע כאן מתיעוד גרסה 4.5.

## 14 כלי AI לשני משחקי ירושלים

מתוך 14 הכלים, שלושה שווים ניסיון: MCP for Blender,‏ HyperFrames ו־TRELLIS.2. שני המשחקים בנויים ב־three.js (גרסה 170) ורצים בדפדפן, ולכן הכלים ל־Unity ול־Unreal לא מתאימים להם. הבדיקה מבוססת על התיעוד והרישיונות. שום כלי לא הותקן ולא הורץ.

### מה כדאי לכל משחק

- **חתול ירושלמי:** Blender לשיפור מודלים קיימים, HyperFrames לטריילר, ו־TRELLIS.2 לחפצים מתמונה, כמו דוכן או דוד שמש.
- **הבית האחרון:** Blender לבניינים, לכלים ולבגדים, ו־HyperFrames לטריילר. TRELLIS.2 מתאים לכלי חרס ולרהיטים, אחרי בדיקה שהצורה נכונה לשנת 66.
- **קול בעברית:** אין כאן פתרון. Kokoro לא כולל עברית, ו"הבית האחרון" כבר מקריא בעברית בקול של המכשיר.
- **מוזיקה:** לשני המשחקים יש כבר מוזיקה מקורית שנוצרה בקוד. ACE-Step הוא רק אפשרות לגיוון.

### כל הכלים

| כלי | החלטה | למה | מה נדרש | רישיון |
| --- | --- | --- | --- | --- |
| 3D artist: [MCP for Blender](https://github.com/ahujasid/blender-mcp) | לנסות | מחבר את קלוד ל־Blender | מחשב עם Blender | GPL-3, חל על הכלי |
| Trailer: [HyperFrames](https://github.com/heygen-com/hyperframes) | לנסות | טריילר מ־HTML ומצילומי משחק | Node ו־FFmpeg, בלי כרטיס מסך מיוחד | Apache 2.0 |
| Image to 3D: [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) | לנסות לחפצים | מוציא GLB עם חומרים | Linux וכרטיס NVIDIA עם 24GB, או הדגמה ברשת | MIT לקוד ולמודל, אבל רכיב NVIDIA שבתהליך מותר למחקר ולהערכה בלבד. לברר לפני שימוש במשחק |
| Rigging: [UniRig](https://github.com/VAST-AI-Research/UniRig) ו־[SkinTokens](https://github.com/VAST-AI-Research/SkinTokens) | בהמשך | שלד לדמויות חדשות, גם חיות. לדמויות הקיימות כבר יש שלד | NVIDIA עם 8GB או 14GB | MIT לקוד |
| Composer: [ACE-Step 1.5](https://github.com/ace-step/ACE-Step-1.5) | בהמשך | יש כבר מוזיקה | גם מתחת ל־6GB, כולל מק | MIT לקוד |
| Director: [Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) | לדלג | מיועד להתחלת משחק חדש, ומוסיף תהליך כבד | Claude Code | MIT |
| World builder: [Infinigen](https://github.com/princeton-vl/infinigen) | לדלג | עולמות אקראיים, ואצלנו העיר נאמנה למפה | מחשב חזק | BSD-3 |
| Voice: [Kokoro](https://github.com/hexgrad/kokoro) | לדלג | אין עברית. אולי לגרסה האנגלית | קל מאוד | Apache 2.0, גם למודל |
| Animator: [HY-Motion](https://github.com/Tencent-Hunyuan/HY-Motion-1.0) | לדלג | בני אדם בלבד, והרישיון חוסם הפצה עולמית | 24GB עד 26GB | Tencent |
| Sound effects: [Hunyuan Foley](https://github.com/Tencent-Hunyuan/HunyuanVideo-Foley) | לדלג | הרישיון חוסם הפצה עולמית | 8GB עד 20GB | Tencent |
| Unity dev: [MCP for Unity](https://github.com/CoplayDev/unity-mcp) | לדלג | רק אם נעבור ל־Unity | Unity | MIT |
| Talking NPCs: [LLMUnity](https://github.com/undreamai/LLMUnity) | לדלג | Unity בלבד | Unity | Apache 2.0 |
| Multiplayer: [Mirror](https://github.com/MirrorNetworking/Mirror) | לדלג | Unity בלבד | Unity | MIT |
| Playtester: [Autopilot](https://github.com/ramenvr/autopilot) | לדלג | Unreal,‏ Unity,‏ Godot ו־Roblox בלבד | אחד מהמנועים | Apache 2.0 |

⚠️ הרישיון של Tencent לא חל באיחוד האירופי, בבריטניה ובדרום קוריאה, ואוסר להשתמש שם גם בתוצרים. משחק שפתוח לכולם ברשת מגיע לשם.

### האם זה עדיף על Meshy לחתול?

לא כצעד ראשון. TRELLIS.2 עם UniRig הוא מסלול פתוח, אבל הוא דורש כרטיס מסך חזק, והתיעוד לא מציע אנימציות מוכנות לחתול. Meshy עובד בלי התקנה וכולל אותן. לא השווינו תוצאות בפועל.

גם קובצי המודל של [UniRig](https://huggingface.co/VAST-AI/UniRig), [SkinTokens](https://huggingface.co/VAST-AI/SkinTokens) ו־[ACE-Step](https://huggingface.co/ACE-Step/Ace-Step1.5) מסומנים ברישיון MIT, שמתיר שימוש מסחרי.
