extends RefCounted

enum Id { GAG, INTERFERENCE, LEG_LOW, LEG_HIGH, ANKLE, SOLE, TOES, LEGS_BOUND, ARM_LOW, ARM_HIGH, WRIST, PALM, FINGERS, ARMS_BOUND, BLINDFOLD, EXHAUSTED, AROUSAL, CLIMAX, AFTERGLOW, CORNER, OIL, BRACED, SCREW, THIN_HOOK, MARK, TINGLE, OVERDRIVE, BREATHLESS, NECK_PRESSURE, SAGE }
# Names follow the status atlas order.
const NAMES := [
	"堵嘴", "施法干扰", "腿部束缚1级", "腿部束缚2级", "脚踝紧并", "脚掌紧并", "脚趾紧并",
	"双腿完全拘束", "手臂束缚1级", "手臂束缚2级", "手腕紧并", "手掌受限", "手指受限",
	"双臂完全拘束", "眼罩遮光", "力竭", "快感干扰", "高潮中", "高潮余韵", "尖锐角落", "润滑", "靠墙", "凸出螺丝", "细挂钩", "淫纹", "麻痒难耐", "无限火力", "呼吸不畅", "颈部压迫", "大贤者"
]

# Shared by the status strip and the field guide.
const IMPACT := {
	Id.SAGE: "下次施法不限部位，必定成功",
	Id.BREATHLESS: "体力恢复速度降低 40%，高潮声降为中声",
	Id.NECK_PRESSURE: "紧勒时体力消耗增加 25%，贴身时增加 10%，松脱后恢复正常",
	Id.GAG:"口部道具栏停用",
	Id.LEG_LOW:"大腿受限，移速降低，更容易摔倒",
	Id.LEG_HIGH:"小腿或脚踝受限，移速大幅降低",
	Id.ANKLE:"双脚并拢，行走变慢",
	Id.SOLE:"移动时更容易摔倒",
	Id.TOES:"摔倒积蓄加快",
	Id.LEGS_BOUND:"移动、起身速度降低",
	Id.ARM_LOW:"手臂能触及的范围缩小",
	Id.ARM_HIGH:"手臂活动范围缩小，无法徒手解开拘束具",
	Id.WRIST:"手部触及范围缩小",
	Id.PALM:"手掌无法辅助挣扎或施法",
	Id.FINGERS:"手指无法辅助施法",
	Id.ARMS_BOUND:"双臂只能在身边小范围活动",
	Id.BLINDFOLD:"视野缩小，魔力控物停用",
	Id.EXHAUSTED:"体力恢复前无法消耗体力",
	Id.BRACED:"靠墙时不会摔倒，还能借力起身"
}
