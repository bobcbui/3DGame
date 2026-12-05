extends RefCounted

const CARBINE := "carbine"
const MACHINE_GUN := "machine_gun"
const ROTARY := "rotary"
const EMPLACEMENT := "emplacement"
const PORTABLE := [CARBINE,MACHINE_GUN,ROTARY]

const PROFILES := {
	CARBINE: {"title":"卡宾枪","capacity":24,"interval":.135,"reload":1.16,"damage":33,"critical":54,"spin":0.0,"pace":1.0,"kick":1.0},
	MACHINE_GUN: {"title":"轻机枪","capacity":64,"interval":.095,"reload":2.28,"damage":25,"critical":42,"spin":0.0,"pace":.87,"kick":.85},
	ROTARY: {"title":"便携加特林","capacity":90,"interval":.070,"reload":2.65,"damage":19,"critical":32,"spin":.46,"pace":.74,"kick":.57},
	EMPLACEMENT: {"title":"固定加特林","capacity":0,"interval":.065,"reload":0.0,"damage":30,"critical":48,"spin":.28,"pace":0.0,"kick":.35},
}
