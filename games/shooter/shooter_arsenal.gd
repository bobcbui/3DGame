extends RefCounted

const CARBINE := "carbine"
const MACHINE_GUN := "machine_gun"
const ROTARY := "rotary"
const CRYSTAL := "crystal_carbine"
const EMPLACEMENT := "emplacement"
const PORTABLE := [CARBINE,MACHINE_GUN,ROTARY,CRYSTAL]

const PROFILES := {
	"ak": {"title":"AK 步枪","capacity":30,"interval":.16,"reload":1.8},
	"m421": {"title":"M421 步枪","capacity":32,"interval":.11,"reload":1.48},
	"sniper": {"title":"观星狙击枪","capacity":5,"interval":.92,"reload":2.35},
	"revolver": {"title":"黄铜左轮","capacity":6,"interval":.42,"reload":1.72},
	"auto_pistol": {"title":"雨燕自动手枪","capacity":18,"interval":.105,"reload":1.02},
	CRYSTAL: {"title":"晶纹卡宾枪","capacity":26,"interval":.145,"reload":1.24,"damage":35,"critical":55,"spin":0.0,"pace":1.0,"kick":.90},
	CARBINE: {"title":"卡宾枪","capacity":24,"interval":.135,"reload":1.16,"damage":33,"critical":54,"spin":0.0,"pace":1.0,"kick":1.0},
	MACHINE_GUN: {"title":"轻机枪","capacity":64,"interval":.095,"reload":2.28,"damage":25,"critical":42,"spin":0.0,"pace":.87,"kick":.85},
	ROTARY: {"title":"便携加特林","capacity":90,"interval":.070,"reload":2.65,"damage":19,"critical":32,"spin":.46,"pace":.74,"kick":.57},
	EMPLACEMENT: {"title":"固定加特林","capacity":0,"interval":.065,"reload":0.0,"damage":30,"critical":48,"spin":.28,"pace":0.0,"kick":.35},
}
