extends StaticBody2D

const DETAILS := {
	"sorting-table":["整理桌","桌边夹着一张清点单。"],
	"service":["检修盖","四角的螺钉微微凸起。"],
	"workbench":["工具台","桌角有台钳"],
	"file-rack":["档案架","文件夹按编号排在架上。"],
	"monitor-console":["监控台","安保终端"],
	"reader-desk":["阅图桌","桌上摊着图纸，灯装在桌沿。"],
	"record-bundles":["成捆文件","外侧有标签"],
	"return-cage":["退件筐","网筐里装着拆下的零件。"],
	"parts-bins":["零件盘","螺钉和垫圈分放在小格里。"],
	"wire-spool":["线盘","线缆绕在线盘上。"],
	"pallet":["托盘","木板间留着叉车插槽。"],
	"stack":["货堆","几箱货物并排码在托盘上。"],
	"scrap-stack":["废料堆","边角料和旧轴套堆在一起。"],
	"robot-jig":["装配台","四角有定位孔"],
	"rotor-tray":["转子托盘","盘里分开放着转子和轴套。"],
	"scope":["示波器","屏幕旁有一排调节旋钮。"],
	"motor-stand":["电机试台","线圈外露"],
	"sewing-bench":["缝纫台","右侧有线轴"],
	"roll-rack":["卷料架","卷料并排架在横杆上。"],
	"stool":["圆凳","坐下恢复体力 +50% · 可卡门"],
	"offcut-basket":["边料筐","筐里散着裁剩的皮料。"],
	"prototype":["样机台","样机接着测试线。"],
	"test-platform":["测试平台","四周有安装孔"],
	"conveyor":["输送带","滚筒将纸箱送向发货区。"],
	"scale":["台秤","称重台边缘装有读数屏。"],
	"flat-cartons":["纸箱板","压平的纸箱叠在一起。"],
	"carton-stack":["纸箱堆","纸箱已经封好，顶面贴着货签。"],
	"wash-sink":["水槽","双格水槽中间装着水龙头。"],
	"mop-cart":["清洁推车","水桶和拖把放在车上。"],
	"clean-stores":["清洁用品","清洁剂和水桶收在一起。"],
	"folded-cloths":["抹布","洗过的布叠在架上。"],
	"salvage":["旧零件台","台上放着拆开的轴承和接头。"],
	"pipe-bundle":["管材","短管用带子捆在一起。"],
	"packing-bench":["包装台","台面上放着封箱胶带和装箱单。"],
	"nightstand":["床头柜","柜顶放着杯子和一本小册子。"],
	"tea-table":["茶几","杯子和纸张摆在桌面上。"],
}
const Height := preload("res://items/item.gd").Height
const LOW_MID := Height.LOW | Height.MEDIUM
const FULL := LOW_MID | Height.HIGH
const HEIGHTS := {
	"monitor-console":LOW_MID, "sorting-table":LOW_MID, "workbench":LOW_MID, "reader-desk":LOW_MID, "robot-jig":LOW_MID, "sewing-bench":LOW_MID,
	"motor-stand":LOW_MID, "prototype":LOW_MID, "salvage":LOW_MID, "packing-bench":LOW_MID,
	"test-platform":Height.LOW, "scale":Height.LOW, "conveyor":LOW_MID, "scope":LOW_MID,
	"file-rack":FULL, "roll-rack":FULL, "return-cage":LOW_MID, "stack":LOW_MID,
	"wash-sink":LOW_MID, "mop-cart":LOW_MID, "carton-stack":LOW_MID, "nightstand":LOW_MID,
	"cart":LOW_MID, "rack":FULL, "divider":FULL
}

const TABLES := ["monitor-console","sorting-table","workbench","reader-desk","robot-jig","motor-stand","sewing-bench",
	"prototype","salvage","packing-bench","test-platform","scale","tea-table"]

static func height_range(id:String)->int:
	return HEIGHTS.get(id,Height.LOW)

static func height_label(id:String)->String:
	match height_range(id):
		FULL:return "低至高"
		LOW_MID:return "低至中"
	return "低"

func screw_contacts(actor,part:StringName)->bool:
	return _contacts_corner(actor,part,Height.LOW,Vector2(2,2),true)

func supports_part(actor,part:StringName)->bool:
	return _contacts_corner(actor,part,tabletop_height(),Vector2.ZERO,false)

func tabletop_height()->int:
	var heights:=height_range(kind)
	if heights & Height.HIGH:return Height.HIGH
	return Height.MEDIUM if heights & Height.MEDIUM else Height.LOW

func _contacts_corner(actor,part:StringName,height:int,margin:Vector2,on_ground:bool)->bool:
	var reach:float=actor.Footprint.CONTACT_REACH
	if global_position.distance_squared_to(actor.global_position)>(extent.length()*0.5+reach)**2:return false
	var inset:=extent*0.5-margin
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			var point:=to_global(inset*Vector2(sign_x,sign_y))
			if actor.environment_contact(part,point,height,on_ground):return true
	return false

var kind:String
var extent:Vector2
var picture:Texture2D

func interaction_label(_actor, _slot: int, _detail := true) -> String:
	return "安保终端"

func interaction_point() -> Vector2:
	return global_position

func survey_bounds()->Rect2:
	return global_transform*Rect2(-extent*.5,extent)

func detail()->Array:
	var data := {"height":height_range(kind)}
	if kind in TABLES:
		data.corner = tabletop_height()
	return [DETAILS[kind][0],DETAILS[kind][1],picture if picture else -1,"",data]
