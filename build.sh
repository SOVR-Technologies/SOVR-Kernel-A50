#!/bin/bash
# =========================================
#         _____              _      
#        |  ___| __ ___  ___| |__   
#        | |_ | '__/ _ \/ __| '_ \  
#        |  _|| | |  __/\__ \ | | | 
#        |_|  |_|  \___||___/_| |_| 
#                              
# =========================================
#  
#  Minty - The kernel build script for Mint
#  The Fresh Project
#  Copyright (C) 2019-2021 TenSeventy7
#  
#  This program is free software: you can redistribute it and/or modify
#  it under the terms of the GNU General Public License as published by
#  the Free Software Foundation, either version 3 of the License, or
#  (at your option) any later version.
#  
#  This program is distributed in the hope that it will be useful,
#  but WITHOUT ANY WARRANTY; without even the implied warranty of
#  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#  GNU General Public License for more details.
#  
#  You should have received a copy of the GNU General Public License
#  along with this program.  If not, see <https://www.gnu.org/licenses/>.
#  
#  =========================
#

# Utility directories
# ccache setup
if command -v ccache &>/dev/null; then
	export USE_CCACHE=1
	export CCACHE_EXEC=$(which ccache)
	CCACHE="ccache "
else
	CCACHE=""
fi

ORIGIN_DIR=$(pwd)
CURRENT_BUILD_USER=$(whoami)

# Toolchain options
BUILD_PREF_COMPILER='clang'
BUILD_PREF_COMPILER_VERSION='neutron'

# Local toolchain directory
TOOLCHAIN=$HOME/toolchains/exynos9610_toolchains_fresh

# External toolchain directory
TOOLCHAIN_EXT=$(pwd)/toolchain

DEVICE_DB_DIR="${ORIGIN_DIR}/Documentation/device-db"

export ARCH=arm64
export SUBARCH=arm64
export ANDROID_MAJOR_VERSION=r
export PLATFORM_VERSION=11.0.0
export $ARCH

script_echo() {
	echo "  $1"
}

exit_script() {
	kill -INT $$
}

download_toolchain() {
	git clone https://gitlab.com/TenSeventy7/exynos9610_toolchains_fresh.git ${TOOLCHAIN_EXT} --single-branch -b ${BUILD_PREF_COMPILER_VERSION} --depth 1 2>&1 | sed 's/^/     /'
	verify_toolchain
}

verify_toolchain() {
	sleep 2
	script_echo " "

	if [[ ${BUILD_PREF_COMPILER_VERSION} == 'neutron' ]]; then
		AOSP_CLANG="${NEUTRON_CLANG_DIR:-$HOME/toolchains/neutron-clang}"

		# GitHub-hosted runners start with an empty toolchain cache on a cache miss.
		# Bootstrap Neutron Clang with its supported AntMan installer instead of
		# aborting before compilation. Keep the install path aligned with CI cache.
		if [[ ! -x "${AOSP_CLANG}/bin/clang" ]]; then
			script_echo "I: Neutron Clang missing; bootstrapping with AntMan..."
			mkdir -p "${AOSP_CLANG}"
			if ! command -v curl >/dev/null 2>&1 || ! command -v wget >/dev/null 2>&1; then
				script_echo "E: curl and wget are required to install Neutron Clang."
				exit_script
			fi
			curl -fL --retry 3 --retry-delay 2 -o "${AOSP_CLANG}/antman" "https://raw.githubusercontent.com/Neutron-Toolchains/antman/main/antman"
			chmod +x "${AOSP_CLANG}/antman"
			(
				cd "${AOSP_CLANG}"
				./antman -S=latest --noconfirm
			)
		fi

		if [[ -x "${AOSP_CLANG}/bin/clang" ]]; then
			script_echo "I: Using Neutron Clang (LLVM 22+) toolchain from ${AOSP_CLANG}"
			export PATH="${AOSP_CLANG}/bin:${TOOLCHAIN_EXT}/bin:$PATH"
			export LD_LIBRARY_PATH="${AOSP_CLANG}/lib:${AOSP_CLANG}/lib64:${TOOLCHAIN_EXT}/lib:$LD_LIBRARY_PATH"
		else
			script_echo "E: Neutron Clang not found at ${AOSP_CLANG}!"
			exit_script
		fi
	elif [[ ${BUILD_PREF_COMPILER_VERSION} == 'clang_15' || ${BUILD_PREF_COMPILER_VERSION} == 'aosp_15' ]]; then
		AOSP_CLANG="$HOME/toolchains/clang-15"
		if [[ -d "${AOSP_CLANG}" ]]; then
			script_echo "I: Using Clang 15 toolchain from ${AOSP_CLANG}"
			export PATH="${AOSP_CLANG}/bin:${TOOLCHAIN_EXT}/bin:$PATH"
			export LD_LIBRARY_PATH="${AOSP_CLANG}/lib:${AOSP_CLANG}/lib64:${TOOLCHAIN_EXT}/lib:$LD_LIBRARY_PATH"
		else
			script_echo "E: Clang 15 not found at ${AOSP_CLANG}!"
			exit_script
		fi
	elif [[ ${BUILD_PREF_COMPILER_VERSION} == 'aosp_14' || ${BUILD_PREF_COMPILER_VERSION} == 'aosp' ]]; then
		AOSP_CLANG="$HOME/toolchains/clang-r450784d"
		if [[ -d "${AOSP_CLANG}" ]]; then
			script_echo "I: Using AOSP Clang 14 toolchain from ${AOSP_CLANG}"
			export PATH="${AOSP_CLANG}/bin:${TOOLCHAIN_EXT}/bin:$PATH"
			export LD_LIBRARY_PATH="${AOSP_CLANG}/lib:${AOSP_CLANG}/lib64:${TOOLCHAIN_EXT}/lib:$LD_LIBRARY_PATH"
		else
			script_echo "E: AOSP Clang 14 not found at ${AOSP_CLANG}!"
			exit_script
		fi
	elif [[ ${BUILD_PREF_COMPILER_VERSION} == 'aosp_17' ]]; then
		AOSP_CLANG="$HOME/toolchains/clang-r487747c"
		if [[ -d "${AOSP_CLANG}" ]]; then
			script_echo "I: Using AOSP Clang 17 toolchain from ${AOSP_CLANG}"
			export PATH="${AOSP_CLANG}/bin:${TOOLCHAIN_EXT}/bin:$PATH"
			export LD_LIBRARY_PATH="${AOSP_CLANG}/lib:${AOSP_CLANG}/lib64:${TOOLCHAIN_EXT}/lib:$LD_LIBRARY_PATH"
		else
			script_echo "E: AOSP Clang 17 not found at ${AOSP_CLANG}!"
			exit_script
		fi
	elif [[ -d "${TOOLCHAIN}" ]]; then
		script_echo "I: Toolchain found at default location"
		export PATH="${TOOLCHAIN}/bin:$PATH"
		export LD_LIBRARY_PATH="${TOOLCHAIN}/lib:$LD_LIBRARY_PATH"
	elif [[ -d "${TOOLCHAIN_EXT}" ]]; then

		script_echo "I: Toolchain found at repository root"

		# Toolchain verified
		:

		export PATH="${TOOLCHAIN_EXT}/bin:$PATH"
		export LD_LIBRARY_PATH="${TOOLCHAIN_EXT}/lib:$LD_LIBRARY_PATH"

		if [[ ${BUILD_KERNEL_CI} == 'true' ]]; then
			if [[ ${BUILD_PREF_COMPILER_VERSION} == 'proton' ]]; then
				sudo mkdir -p /root/build/install/aarch64-linux-gnu
				sudo cp -r "${TOOLCHAIN_EXT}/lib" /root/build/install/aarch64-linux-gnu/

				sudo chown ${CURRENT_BUILD_USER} /root
				sudo chown ${CURRENT_BUILD_USER} /root/build
				sudo chown ${CURRENT_BUILD_USER} /root/build/install
				sudo chown ${CURRENT_BUILD_USER} /root/build/install/aarch64-linux-gnu
				sudo chown ${CURRENT_BUILD_USER} /root/build/install/aarch64-linux-gnu/lib
			fi
		fi
	else
		script_echo "I: Toolchain not found at default location or repository root"
		script_echo "   Downloading recommended toolchain at ${TOOLCHAIN_EXT}..."
		download_toolchain
	fi

	# Proton Clang 13
	# export CLANG_TRIPLE=aarch64-linux-gnu-
	export CROSS_COMPILE=aarch64-linux-gnu-
	export CROSS_COMPILE_ARM32=arm-linux-gnueabi-
	export CC=${BUILD_PREF_COMPILER}
}

update_magisk() {
	script_echo " "
	script_echo "I: Updating Magisk..."

	if [[ "x${BUILD_KERNEL_MAGISK_BRANCH}" == "xcanary" ]]; then
		MAGISK_BRANCH="canary"
	elif [[ "x${BUILD_KERNEL_MAGISK_BRANCH}" == "xlocal" ]]; then
		MAGISK_BRANCH="local"
	else
		MAGISK_BRANCH=""
	fi

	${ORIGIN_DIR}/usr/magisk/update_magisk.sh ${MAGISK_BRANCH} 2>&1 | sed 's/^/     /'
}

fill_magisk_config() {
	MAGISK_USR_DIR="${ORIGIN_DIR}/usr/magisk/"

	script_echo " "
	script_echo "I: Configuring Magisk..."

	if [[ -f "$MAGISK_USR_DIR/backup_magisk" ]]; then
		rm "$MAGISK_USR_DIR/backup_magisk"
	fi

	echo "KEEPVERITY=true" >> "$MAGISK_USR_DIR/backup_magisk"
	echo "KEEPFORCEENCRYPT=true" >> "$MAGISK_USR_DIR/backup_magisk"
	echo "RECOVERYMODE=false" >> "$MAGISK_USR_DIR/backup_magisk"
	echo "PREINITDEVICE=userdata" >> "$MAGISK_USR_DIR/backup_magisk"

	# Create a unique random seed per-build
	script_echo "   - Generating a unique random seed for this build..."
	RANDOMSEED=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 16)
	echo "RANDOMSEED=0x$RANDOMSEED" >> "$MAGISK_USR_DIR/backup_magisk"
}

show_usage() {
	script_echo "Usage: ./build.sh -d|--device <device> -v|--variant <variant> [main options]"
	script_echo " "
	script_echo "Main options:"
	script_echo "-d, --device <device>     Set build device to build the kernel for. Required."
	script_echo "-a, --android <version>   Set Android version to build the kernel for. (Default: 11)"
	script_echo "-v, --variant <variant>   Set build variant to build the kernel for. Required."
	script_echo " "
	script_echo "-n, --no-clean            Do not clean and update Magisk before build."
	script_echo "-k, --ksu                 Enable the integrated KernelSU Next v3.4.2 native kernel root."
	script_echo "-m, --magisk [canary]     Pre-root the kernel with Magisk. Optional flag to use canary builds."
	script_echo "                          Not available for 'recovery' variant."
	script_echo "-p, --permissive          Build kernel with SELinux fully permissive. NOT RECOMMENDED!"
	script_echo "-e, --enforcing           Build kernel with strict SELinux Enforcing (default)."
	script_echo " "
	script_echo "-h, --help                Show this message."
	script_echo " "
	script_echo "Variant options:"
	script_echo "    oneui: Build Mint for use with stock and One UI-based ROMs."
	script_echo "     aosp: Build Mint for use with AOSP and AOSP-based Generic System Images (GSIs)."
	script_echo " recovery: Build Mint for use with recovery device trees. Doesn't build a ZIP."
	script_echo " "
	script_echo "Supported devices:"
	script_echo "  a50 (Samsung Galaxy A50)"
	script_echo " a50s (Samsung Galaxy A50s)"
	exit_script
}

merge_config() {
	if [[ ! -e "${SUB_CONFIGS_DIR}/mint_${1}.config" ]]; then
		script_echo "E: Subconfig not found on config DB!"
		script_echo "   ${SUB_CONFIGS_DIR}/mint_${1}.config"
		script_echo "   Make sure it is in the proper directory."
		script_echo " "
		exit_script
	else
		echo "$(cat "${SUB_CONFIGS_DIR}/mint_${1}.config")" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	fi
}

set_android_version() {
	# Keep the kernel build metadata aligned with the Android userspace target.
	PLATFORM_VERSION="${BUILD_ANDROID_PLATFORM}.0.0"
	echo "CONFIG_MINT_PLATFORM_VERSION=${BUILD_ANDROID_PLATFORM}" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
}

get_devicedb_info() {
	if [[ ! -e "${DEVICE_DB_DIR}/${BUILD_DEVICE_NAME}.sh" ]]; then
		script_echo "E: Device info not found from device DB!"
		script_echo "   ${DEVICE_DB_DIR}/${BUILD_DEVICE_NAME}.sh"
		script_echo "   Make sure it is in the proper directory."
		script_echo " "
		exit_script
	else
		source "${DEVICE_DB_DIR}/${BUILD_DEVICE_NAME}.sh"
	fi
}

check_defconfig() {
	if [[ ! -e "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_CONFIG}" ]]; then
		script_echo "E: Defconfig not found!"
		script_echo "   ${BUILD_CONFIG_DIR}/${BUILD_DEVICE_CONFIG}"
		script_echo "   Make sure it is in the proper directory."
		script_echo ""
		exit_script
	else
		echo "$(cat "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_CONFIG}")" > "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	fi
}

build_kernel() {
	sleep 3
	script_echo " "
	BUILD_JOBS=${BUILD_JOBS:-$(nproc --all)}

	if [[ ${BUILD_PREF_COMPILER_VERSION} == 'neutron' || ${BUILD_PREF_COMPILER_VERSION} == 'clang_15' || ${BUILD_PREF_COMPILER_VERSION} == 'aosp_15' || ${BUILD_PREF_COMPILER_VERSION} == 'aosp_14' || ${BUILD_PREF_COMPILER_VERSION} == 'aosp_17' || ${BUILD_PREF_COMPILER_VERSION} == 'aosp' ]]; then
		make -C $(pwd) CC="${CCACHE}${BUILD_PREF_COMPILER}" HOSTCC="${CCACHE}clang" HOSTCXX="${CCACHE}clang++" AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip LLVM_IAS=1 KCFLAGS="-Wno-error=gnu-variable-sized-type-not-at-end" ${BUILD_DEVICE_TMP_CONFIG} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
		make -C $(pwd) CC="${CCACHE}${BUILD_PREF_COMPILER}" HOSTCC="${CCACHE}clang" HOSTCXX="${CCACHE}clang++" AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip LLVM_IAS=1 KCFLAGS="-Wno-error=gnu-variable-sized-type-not-at-end" -j${BUILD_JOBS} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
	elif [[ ${BUILD_PREF_COMPILER_VERSION} == 'rui' ]]; then
		make -C $(pwd) CC=${BUILD_PREF_COMPILER} LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip ${BUILD_DEVICE_TMP_CONFIG} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
		make -C $(pwd) CC=${BUILD_PREF_COMPILER} LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip -j${BUILD_JOBS} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
	elif [[ ${BUILD_PREF_COMPILER_VERSION} == 'proton' ]]; then
		make -C $(pwd) CC="${CCACHE}${BUILD_PREF_COMPILER}" HOSTCC="${CCACHE}clang" HOSTCXX="${CCACHE}clang++" AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip ${BUILD_DEVICE_TMP_CONFIG} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
		make -C $(pwd) CC="${CCACHE}${BUILD_PREF_COMPILER}" HOSTCC="${CCACHE}clang" HOSTCXX="${CCACHE}clang++" AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip -j${BUILD_JOBS} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
	elif [[ ${BUILD_PREF_COMPILER_VERSION} == 'google_snowcone' ]]; then
		# google_snowcone (aka Clang 12 for Android) uses an additional 'LLVM=1' flag
		make -C $(pwd) CC=${BUILD_PREF_COMPILER} LLVM=1 AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip ${BUILD_DEVICE_TMP_CONFIG} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
		make -C $(pwd) CC=${BUILD_PREF_COMPILER} LLVM=1 AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip -j${BUILD_JOBS} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
	elif [[ ${BUILD_PREF_COMPILER} == 'clang' ]]; then
		make -C $(pwd) CC=${BUILD_PREF_COMPILER} LLVM=1 ${BUILD_DEVICE_TMP_CONFIG} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
		make -C $(pwd) CC=${BUILD_PREF_COMPILER} LLVM=1 -j${BUILD_JOBS} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
	else
		make -C $(pwd) ${BUILD_DEVICE_TMP_CONFIG} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
		make -C $(pwd) -j${BUILD_JOBS} LOCALVERSION="${LOCALVERSION}" 2>&1 | sed 's/^/     /'
	fi
}

build_image() {
	if [[ -e "$(pwd)/arch/arm64/boot/Image" ]]; then
		script_echo " "
		script_echo "I: Building kernel image..."
		script_echo "    Header/Page size: ${DEVICE_KERNEL_HEADER}/${DEVICE_KERNEL_PAGESIZE}"
		script_echo "      Board and base: ${DEVICE_KERNEL_BOARD}/${DEVICE_KERNEL_BASE}"
		script_echo " "
		script_echo "     Android Version: ${PLATFORM_VERSION}"
		script_echo "Security patch level: ${PLATFORM_PATCH_LEVEL}"

		local BOOT_CMDLINE="loop.max_part=7"
		if [[ ${BUILD_KERNEL_PERMISSIVE} == 'true' ]]; then
			BOOT_CMDLINE="androidboot.selinux=permissive ${BOOT_CMDLINE}"
		fi

		${ORIGIN_DIR}/tools/make/bin/mkbootimg \
				  --kernel $(pwd)/arch/arm64/boot/Image \
				  --cmdline "${BOOT_CMDLINE}" --board "$DEVICE_KERNEL_BOARD" \
				  --base $DEVICE_KERNEL_BASE --pagesize $DEVICE_KERNEL_PAGESIZE \
				  --kernel_offset $DEVICE_KERNEL_OFFSET --ramdisk_offset $DEVICE_RAMDISK_OFFSET \
				  --second_offset $DEVICE_SECOND_OFFSET --tags_offset $DEVICE_TAGS_OFFSET \
				  --os_version "$PLATFORM_VERSION" --os_patch_level "$PLATFORM_PATCH_LEVEL" \
				  --header_version $DEVICE_KERNEL_HEADER --hashtype $DEVICE_DTB_HASHTYPE \
				  -o ${ORIGIN_DIR}/tools/make/boot.img

		if [[ ! -f ${ORIGIN_DIR}/tools/make/boot.img ]]; then
			script_echo " "
			script_echo "E: Kernel image not built successfully!"
			script_echo "   Errors can be fround from above."
			sleep 3
			exit_script
		fi

	else
		script_echo "E: Image not built!"
		script_echo "   Errors can be fround from above."
		sleep 3
		exit_script
	fi
}

export_image() {
	if [[ -e "$(pwd)/arch/arm64/boot/Image" ]]; then
		script_echo " "
		script_echo "I: Exporting kernel image..."
		mv -f $(pwd)/arch/arm64/boot/Image ${BUILD_KERNEL_OUTPUT}
	else
		script_echo "E: Image not built!"
		script_echo "   Errors can be fround from above."
		sleep 3
		exit_script
	fi
}

build_dtb() {
	$(pwd)/tools/dtb/mkdtboimg cfg_create \
			--dtb-dir=$(pwd) \
			$(pwd)/tools/dtb/dtb.img \
			"$(pwd)/arch/arm64/boot/config/exynos9610-${BUILD_DEVICE_NAME}.dtb.config"
}

build_dtbo() {
	$(pwd)/tools/dtb/mkdtboimg cfg_create \
			--dtb-dir=$(pwd) \
			$(pwd)/tools/dtb/dtbo.img \
			"$(pwd)/arch/arm64/boot/config/exynos9610-${BUILD_DEVICE_NAME}.dtbo.config"
}

set_file_name() {
ZIP_ONEUI_VERSION=""

if [[ ${BUILD_KERNEL_CODE} == "oneui" ]]; then
	ZIP_ONEUI_VERSION="$((${BUILD_ANDROID_PLATFORM} - 8))"
fi

if [[ ${BUILD_KERNEL_PERMISSIVE} == 'true' ]]; then
	FILE_NAME_SELINUX="Permissive"
else
	FILE_NAME_SELINUX="Enforcing"
fi

if [[ ! -z ${BUILD_KERNEL_BRANCH} ]]; then

	if [[ ${BUILD_KERNEL_BRANCH} == *"android-"* ]]; then
		BUILD_KERNEL_BRANCH='mainline'
	fi

	if [[ ${BUILD_KERNEL_BRANCH} == "mainline" ]]; then
		LOCALVERSION=" - Mint ${KERNEL_BUILD_VERSION}"
		export LOCALVERSION=" - Mint ${KERNEL_BUILD_VERSION}"

		if [[ ${BUILD_KERNEL_MAGISK} == 'true' ]]; then
			FILE_OUTPUT=Mint-${KERNEL_BUILD_VERSION}.A${BUILD_ANDROID_PLATFORM}_${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}_${BUILD_DEVICE_NAME^}.zip
		else
			FILE_OUTPUT=Mint-${KERNEL_BUILD_VERSION}.A${BUILD_ANDROID_PLATFORM}_${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}-NoRoot_${BUILD_DEVICE_NAME^}.zip
		fi
	else
		LOCALVERSION=" - Mint Beta ${GITHUB_RUN_NUMBER}"
		export LOCALVERSION=" - Mint Beta ${GITHUB_RUN_NUMBER}"

		if [[ ${BUILD_KERNEL_MAGISK} == 'true' ]]; then
			FILE_OUTPUT=MintBeta-${GITHUB_RUN_NUMBER}.A${BUILD_ANDROID_PLATFORM}.${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}-${FILE_NAME_SELINUX}_${BUILD_DEVICE_NAME^}.CI.zip
		else
			FILE_OUTPUT=MintBeta-${GITHUB_RUN_NUMBER}.A${BUILD_ANDROID_PLATFORM}.${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}-${FILE_NAME_SELINUX}-NoRoot_${BUILD_DEVICE_NAME^}.CI.zip
		fi
	fi
else
	SOVR_VERSION="v4.3"
	SOVR_VERSION_NUM="${SOVR_VERSION#v}"
	if [[ ${BUILD_KERNEL_CODE} == "oneui" && ${BUILD_ANDROID_PLATFORM} == 14 ]]; then
		SOVR_BETA_TAG=""
		SOVR_BETA_LOCAL=""
		SOVR_IS_BETA="false"
	else
		SOVR_BETA_TAG="-BETA"
		SOVR_BETA_LOCAL="-BETA"
		SOVR_IS_BETA="true"
	fi

	if [[ ${BUILD_KERNEL_PERMISSIVE} == 'true' ]]; then
		SOVR_SELINUX_TAG="_Permissive"
		SOVR_SELINUX_LOCAL=" Permissive"
	else
		SOVR_SELINUX_TAG=""
		SOVR_SELINUX_LOCAL=" Enforcing"
	fi

	if [[ ${BUILD_KERNEL_KSU} == 'true' ]]; then
		FILE_OUTPUT=SOVR-Kernel-${SOVR_VERSION}${SOVR_BETA_TAG}.A${BUILD_ANDROID_PLATFORM}_${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}_${BUILD_DEVICE_NAME^}_KSU${SOVR_SELINUX_TAG}.zip
		LOCALVERSION=" OpenELA + ELTS - SOVR ${SOVR_VERSION_NUM}${SOVR_BETA_LOCAL}${SOVR_SELINUX_LOCAL} KSU"
	elif [[ ${BUILD_KERNEL_MAGISK} == 'true' ]]; then
		FILE_OUTPUT=SOVR-Kernel-${SOVR_VERSION}${SOVR_BETA_TAG}.A${BUILD_ANDROID_PLATFORM}_${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}_${BUILD_DEVICE_NAME^}_Magisk${SOVR_SELINUX_TAG}.zip
		LOCALVERSION=" OpenELA + ELTS - SOVR ${SOVR_VERSION_NUM}${SOVR_BETA_LOCAL}${SOVR_SELINUX_LOCAL} Magisk"
	else
		FILE_OUTPUT=SOVR-Kernel-${SOVR_VERSION}${SOVR_BETA_TAG}.A${BUILD_ANDROID_PLATFORM}_${FILE_KERNEL_CODE}${ZIP_ONEUI_VERSION}_${BUILD_DEVICE_NAME^}${SOVR_SELINUX_TAG}.zip
		LOCALVERSION=" OpenELA + ELTS - SOVR ${SOVR_VERSION_NUM}${SOVR_BETA_LOCAL}${SOVR_SELINUX_LOCAL} Non-KSU"
	fi

	BUILD_KERNEL_BRANCH='sovr'
	export LOCALVERSION="${LOCALVERSION}"
fi
}

build_package() {
	script_echo " "
	script_echo "I: Building kernel ZIP..."

	local PKG_SRC="${ORIGIN_DIR}/tools/make/package"
	local PKG_STAGE
	PKG_STAGE=$(mktemp -d "/tmp/sovr_pkg.XXXXXX")
	cp -a "${PKG_SRC}/META-INF" "${PKG_SRC}/tools" "${PKG_SRC}/LICENSE" "${PKG_SRC}/banner" "${PKG_SRC}/mint.sh" "${PKG_STAGE}/"

	# Include ONLY variant/version-specific installer assets
	if [[ ${BUILD_KERNEL_CODE} == "aosp" ]]; then
		cp -a "${PKG_SRC}/files_aosp" "${PKG_STAGE}/"
		mkdir -p "${PKG_STAGE}/patch"
		cp -a "${PKG_SRC}/patch/init.zram.rc" "${PKG_STAGE}/patch/"
	elif [[ ${BUILD_KERNEL_CODE} == "oneui" ]]; then
		if [[ ${BUILD_ANDROID_PLATFORM} -eq 11 ]]; then
			cp -a "${PKG_SRC}/files_oneui" "${PKG_STAGE}/"
			mkdir -p "${PKG_STAGE}/patch"
			cp -a "${PKG_SRC}/patch/init.ramplus.rc" "${PKG_SRC}/patch/init.pageboost.rc" "${PKG_STAGE}/patch/"
		elif [[ ${BUILD_ANDROID_PLATFORM} -eq 12 || ${BUILD_ANDROID_PLATFORM} -eq 13 ]]; then
			cp -a "${PKG_SRC}/files_fresh" "${PKG_STAGE}/"
		fi
	fi

	# Stage the kernel image. Android 17 One UI 9 ports may carry a ROM-specific
	# DTB partition; do not replace it with the generic SOVR build DTB.
	mv "${ORIGIN_DIR}/arch/arm64/boot/Image" "${PKG_STAGE}/Image" -f
	if [[ ${BUILD_ANDROID_PLATFORM} -eq 17 ]]; then
		script_echo "I: Android 17 port target: preserving the ROM-provided DTB partition."
	else
		mv "${ORIGIN_DIR}/arch/arm64/boot/dtb_exynos.img" "${PKG_STAGE}/dtb.img" -f
	fi

	# Make the manifest
	local PROP_FILE="${PKG_STAGE}/mint.prop"
	echo "ro.mint.build.date=${BUILD_DATE}" > "${PROP_FILE}"
	echo "ro.mint.build.branch=${BUILD_KERNEL_BRANCH}" >> "${PROP_FILE}"
	echo "ro.mint.droid.device=${BUILD_DEVICE_NAME^}" >> "${PROP_FILE}"
	echo "ro.mint.droid.variant=${FILE_KERNEL_CODE^}" >> "${PROP_FILE}"

	if [[ ${BUILD_KERNEL_BRANCH} == "mainline" ]]; then
		echo "ro.mint.droid.beta=false" >> "${PROP_FILE}"
		echo "ro.mint.build.version=${KERNEL_BUILD_VERSION}" >> "${PROP_FILE}"
	elif [[ ${BUILD_KERNEL_BRANCH} == "sovr" ]]; then
		echo "ro.mint.droid.beta=${SOVR_IS_BETA:-false}" >> "${PROP_FILE}"
		echo "ro.mint.build.version=${SOVR_VERSION:-v4.3}${SOVR_BETA_TAG}" >> "${PROP_FILE}"
	else
		echo "ro.mint.droid.beta=true" >> "${PROP_FILE}"
		echo "ro.mint.build.version=${GITHUB_RUN_NUMBER}" >> "${PROP_FILE}"
	fi

	echo "ro.mint.droid.android=${BUILD_ANDROID_PLATFORM}" >> "${PROP_FILE}"
	echo "ro.mint.droid.platform=11-17" >> "${PROP_FILE}"
	echo "ro.mint.droid.selinux=${FILE_NAME_SELINUX}" >> "${PROP_FILE}"

	# Device support
	echo "ro.mint.device.name1=${BUILD_DEVICE_NAME}" >> "${PROP_FILE}"
	echo "ro.mint.device.name2=${BUILD_DEVICE_NAME}xx" >> "${PROP_FILE}"
	echo "ro.mint.device.name3=${BUILD_DEVICE_NAME}dd" >> "${PROP_FILE}"
	echo "ro.mint.device.name4=${BUILD_DEVICE_NAME}ser" >> "${PROP_FILE}"
	echo "ro.mint.device.name5=${BUILD_DEVICE_NAME}ltn" >> "${PROP_FILE}"
	if [[ "${BUILD_DEVICE_NAME}" == "a50" ]]; then
		echo "ro.mint.device.name6=a50ub" >> "${PROP_FILE}"
		echo "ro.mint.device.name7=a50x" >> "${PROP_FILE}"
		echo "ro.mint.device.name8=a505f" >> "${PROP_FILE}"
		echo "ro.mint.device.name9=a505fn" >> "${PROP_FILE}"
		echo "ro.mint.device.name10=a505g" >> "${PROP_FILE}"
		echo "ro.mint.device.name11=a505gn" >> "${PROP_FILE}"
		echo "ro.mint.device.name12=a505gt" >> "${PROP_FILE}"
		echo "ro.mint.device.name13=a505n" >> "${PROP_FILE}"
		echo "ro.mint.device.name14=a505u" >> "${PROP_FILE}"
		echo "ro.mint.device.name15=a505u1" >> "${PROP_FILE}"
		echo "ro.mint.device.name16=a505w" >> "${PROP_FILE}"
		echo "ro.mint.device.name17=a505yn" >> "${PROP_FILE}"
	fi

	cd "${PKG_STAGE}"
	zip -9 -r ./${FILE_OUTPUT} ./* 2>&1 | sed 's/^/     /'
	mv ./${FILE_OUTPUT} "${BUILD_KERNEL_OUTPUT}"
	cd "${ORIGIN_DIR}"
	rm -rf "${PKG_STAGE}" 
	WIN_OUTPUT_DIR="${WIN_OUTPUT_DIR-/mnt/d/Kernels/SOVR A50}"
	if [[ -d "${WIN_OUTPUT_DIR}" ]]; then
		script_echo "I: Copying ${FILE_OUTPUT} to Windows folder (${WIN_OUTPUT_DIR})..."
		cp -f "${BUILD_KERNEL_OUTPUT}" "${WIN_OUTPUT_DIR}/${FILE_OUTPUT}"
	fi
	cd ${ORIGIN_DIR}
}

script_echo ' '
script_echo '==============================================='
script_echo "                       _       _               "
script_echo "                 /\/\ (_)_ __ | |_             "
script_echo "                /    \| | '_ \| __|            "
script_echo "               / /\/\ \ | | | | |_             "
script_echo "               \/    \/_|_| |_|\__|            "
script_echo "                                               "
script_echo '==============================================='
script_echo '           Minty - Kernel Build Script         '
script_echo '            Part of The Fresh Project          '
script_echo '       by TenSeventy7 - Licensed in GPLv3      '
script_echo '                                               '
script_echo '       Originally built for Project ShadowX    '
script_echo '==============================================='
script_echo ' '

POSITIONAL=()
while [[ $# -gt 0 ]]; do
  key="$1"

  case $key in
    -d|--device)
      BUILD_DEVICE_NAME=`echo ${2} | tr 'A-Z' 'a-z'`
      shift; shift # past value
      ;;
    -a|--android)
      BUILD_ANDROID_PLATFORM=`echo ${2} | tr 'A-Z' 'a-z'`

		  if [[ ! ${BUILD_ANDROID_PLATFORM} =~ ^[0-9]+$ ]]; then
				script_echo "E: Wrong Android version syntax!"
				script_echo " "
				show_usage
		  fi
      
      shift; shift # past value
      ;;
    -v|--variant)
      BUILD_KERNEL_CODE=`echo ${2} | tr 'A-Z' 'a-z'`
      shift; shift # past value
      ;;
    -c|--automated)
      BUILD_KERNEL_CI='true'
      shift
      ;;
    -n|--no-clean)
      BUILD_KERNEL_DIRTY='true'
      shift
      ;;
    -k|--ksu)
      BUILD_KERNEL_KSU='true'
      shift
      ;;
    -m|--magisk)
      BUILD_KERNEL_MAGISK='true'
      BUILD_KERNEL_MAGISK_BRANCH=`echo ${2} | tr 'A-Z' 'a-z'`

      # Shift twice if asking for canary or local builds. Otherwise, shift only once.
      if [[ "x${BUILD_KERNEL_MAGISK_BRANCH}" == "xcanary" ]]; then
      	shift
      elif [[ "x${BUILD_KERNEL_MAGISK_BRANCH}" == "xlocal" ]]; then
      	shift
      fi
      
      shift # past value
      ;;
    -p|--permissive)
      BUILD_KERNEL_PERMISSIVE='true'
      shift
      ;;
    -e|--enforcing)
      BUILD_KERNEL_PERMISSIVE='false'
      shift
      ;;
    -t|--toolchain)
      BUILD_PREF_COMPILER_VERSION="${2:-neutron}"
      shift; shift
      ;;
    -h|--help)
      SCRIPT_SHOW_HELP='true'
      shift
      ;;
    --default)
      DEFAULT=YES
      shift # past value
      ;;
    *)    # unknown option
      POSITIONAL+=("$1") # save it in an array for later
      shift # past argument
      ;;
  esac
done

set -- "${POSITIONAL[@]}" # restore positional parameters

if [[ ${SCRIPT_SHOW_HELP} == 'true' ]]; then
	show_usage
fi

# Build variables - DO NOT CHANGE
VERSION=$(grep -m 1 VERSION "$(pwd)/Makefile" | sed 's/^.*= //g')
PATCHLEVEL=$(grep -m 1 PATCHLEVEL "$(pwd)/Makefile" | sed 's/^.*= //g')
SUBLEVEL=$(grep -m 1 SUBLEVEL "$(pwd)/Makefile" | sed 's/^.*= //g')

BUILD_KERNEL_BRANCH=${GITHUB_REF##*/}
BUILD_DATE=$(date +%s)
BUILD_CONFIG_DIR=$(pwd)/arch/arm64/configs
SUB_CONFIGS_DIR=${ORIGIN_DIR}/kernel/configs
BUILD_OUTPUT_DIR=$(pwd)/output

# Retrofit: 'fresh' variant now points to 'oneui' 
if [[ ${BUILD_KERNEL_CODE} == "fresh" ]]; then
	BUILD_KERNEL_CODE='oneui'
fi

if [[ -z ${BUILD_KERNEL_CODE} ]]; then
	script_echo "E: No variant selected!"
	script_echo " "
	show_usage
else
	if [[ ! -e "${SUB_CONFIGS_DIR}/mint_variant_${BUILD_KERNEL_CODE}.config" ]]; then
		script_echo "E: Variant is not valid!"
		script_echo " "
		show_usage
	fi
fi

if [[ -z ${BUILD_KERNEL_MAGISK} ]]; then
	BUILD_KERNEL_MAGISK='false'
fi

BUILD_DEVICE_CONFIG=exynos9610-${BUILD_DEVICE_NAME}_core_defconfig
BUILD_DEVICE_TMP_CONFIG=tmp_exynos9610-${BUILD_DEVICE_NAME}_${BUILD_KERNEL_CODE}_defconfig
BUILD_DEVICE_OUTPUT=${BUILD_OUTPUT_DIR}/${BUILD_DEVICE_NAME}

if [[ ! -e "${DEVICE_DB_DIR}/kernel_info.sh" ]]; then
	script_echo "E: Kernel info not found from DB!"
	script_echo "   ${DEVICE_DB_DIR}/kernel_info.sh"
	script_echo "   Make sure it is in the proper directory."
	script_echo " "
	exit_script
else
	source "${DEVICE_DB_DIR}/kernel_info.sh"
fi

if [[ -z ${BUILD_ANDROID_PLATFORM} ]]; then
	BUILD_ANDROID_PLATFORM=11
fi

if [[ ${BUILD_KERNEL_CODE} == "aosp" ]]; then
	FILE_KERNEL_CODE='AOSP'
elif [[ ${BUILD_KERNEL_CODE} == "oneui" ]]; then
	FILE_KERNEL_CODE='OneUI'
else
	FILE_KERNEL_CODE='Recovery'
fi

set_file_name

if [[ ${BUILD_KERNEL_CODE} == 'recovery' ]]; then
	BUILD_KERNEL_OUTPUT="${ORIGIN_DIR}/Image"
else
	BUILD_KERNEL_OUTPUT="${ORIGIN_DIR}/${FILE_OUTPUT}"
fi

if [[ -z ${BUILD_DEVICE_NAME} ]]; then
	script_echo "E: No device selected to build kernel!"
	script_echo " "
	show_usage
else
	script_echo "I: Selected device:    ${BUILD_DEVICE_NAME}"
	script_echo "   Selected variant:   ${FILE_KERNEL_CODE}"
	script_echo "   Kernel version:     ${VERSION}.${PATCHLEVEL}.${SUBLEVEL}"
	script_echo "   Android version:    ${BUILD_ANDROID_PLATFORM}"
	script_echo "   SELinux mode:       ${FILE_NAME_SELINUX}"
	script_echo "   Magisk-enabled:     ${BUILD_KERNEL_MAGISK}"
	script_echo "   Output ZIP file:    ${BUILD_KERNEL_OUTPUT}"
fi

verify_toolchain

if [[ ${BUILD_KERNEL_CI} == 'true' ]]; then
	export KBUILD_BUILD_USER=Clembot
	export KBUILD_BUILD_HOST=Lumiose-CI

	script_echo " "
	script_echo "I: Beep boop! CI build!"
else
	export KBUILD_BUILD_USER="rui"
	export KBUILD_BUILD_HOST="sovr-tech"
fi

if [[ ${BUILD_KERNEL_DIRTY} == 'true' ]]; then
	script_echo " "
	script_echo "I: Dirty build!"
else
	script_echo " "
	script_echo "I: Clean build!"
	make CC=${BUILD_PREF_COMPILER} clean 2>&1 | sed 's/^/     /'
	make CC=${BUILD_PREF_COMPILER} mrproper 2>&1 | sed 's/^/     /'
fi

check_defconfig
get_devicedb_info

# All variants get semi-Knox while we're fixing compile issues
merge_config partial-deknox-${BUILD_ANDROID_PLATFORM}
merge_config mali-${BUILD_ANDROID_PLATFORM}
merge_config variant_${BUILD_KERNEL_CODE}

if [[ ${BUILD_KERNEL_KSU} == 'true' ]]; then
	script_echo "I: Injecting CONFIG_KSU=y and SuSFS into defconfig..."
	echo "CONFIG_KSU=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_MANUAL_HOOK=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "# CONFIG_KSU_KPROBES_HOOK is not set" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_HAS_MAGIC_MOUNT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SUS_PATH=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SUS_MOUNT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_AUTO_ADD_SUS_KSU_DEFAULT_MOUNT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_AUTO_ADD_SUS_BIND_MOUNT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SUS_KSTAT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SUS_OVERLAYFS=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_TRY_UMOUNT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_AUTO_ADD_TRY_UMOUNT_FOR_BIND_MOUNT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SPOOF_UNAME=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_ENABLE_LOG=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_OPEN_REDIRECT=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "CONFIG_KSU_SUSFS_SUS_MAP=y" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
else
	echo "# CONFIG_KSU is not set" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "# CONFIG_KSU_MANUAL_HOOK is not set" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "# CONFIG_KSU_KPROBES_HOOK is not set" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
	echo "# CONFIG_KSU_SUSFS is not set" >> "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
fi

if [[ ${BUILD_KERNEL_PERMISSIVE} == 'true' ]]; then
	script_echo "WARNING! You're building this kernel in permissive mode!"
	script_echo "         This is insecure and may make your device vulnerable"
	script_echo "         This kernel has NO RESPONSIBILITY on whatever happens next."
	merge_config selinux-permissive
elif [[ ${BUILD_KERNEL_CODE} != 'recovery' ]]; then
	script_echo "I: Building kernel in strict SELinux Enforcing mode."
	merge_config selinux-enforcing
fi

if [[ ${BUILD_KERNEL_MAGISK} == 'true' ]]; then
	if [[ ${BUILD_KERNEL_CODE} == 'recovery' ]]; then
		script_echo " "
		script_echo "I: Recovery variant selected."
		script_echo "   Magisk is not an available option to allow recovery to boot."
		script_echo "   Patch the image using Magisk manually to get root."
		merge_config non-root
		sleep 3
	else
		merge_config pre-root

		if [[ ! ${BUILD_KERNEL_DIRTY} == 'true' ]]; then
			update_magisk
		fi

		fill_magisk_config
	fi
else
	merge_config non-root
fi

# Use appropriate DTB when building AOSP or One UI 14
if [[ ${BUILD_KERNEL_CODE} == "aosp" ]]; then
	if [[ ${BUILD_ANDROID_PLATFORM} -ge 14 ]]; then
		script_echo "I: Copying Android 14 EROFS DTB file for use with AOSP on Android 14 base (Fresh 6)."
		cp -f $(pwd)/arch/arm64/boot/dts/exynos/aosp14/exynos9610.dts $(pwd)/arch/arm64/boot/dts/exynos/
	else
		script_echo "I: Copying no-product DTB file for use with legacy AOSP ROMs."
		cp -f $(pwd)/arch/arm64/boot/dts/exynos/aosp/exynos9610.dts $(pwd)/arch/arm64/boot/dts/exynos/
	fi
elif [[ ${BUILD_ANDROID_PLATFORM} -ge 14 ]] && [[ ${BUILD_KERNEL_CODE} == "oneui" ]]; then
	script_echo "I: Copying One UI 14 EROFS DTB file for use with Fresh 6 / One UI 6."
	cp -f $(pwd)/arch/arm64/boot/dts/exynos/oneui14/exynos9610.dts $(pwd)/arch/arm64/boot/dts/exynos/
fi

set_android_version
build_kernel

if [[ ${BUILD_KERNEL_CODE} == 'recovery' ]]; then
	export_image 
else
	build_image
	build_package
fi

# Restore default One UI DTB if AOSP or OneUI 14 was built
if [[ ${BUILD_KERNEL_CODE} == "aosp" ]] || [[ ${BUILD_ANDROID_PLATFORM} -ge 14 ]]; then
	git checkout arch/arm64/boot/dts/exynos/exynos9610.dts 2>/dev/null || true
fi

TIME_NOW=$(date +%s)
BUILD_TIME=$((TIME_NOW-BUILD_DATE))
BUILD_TIME_STR=$(printf '%02dh:%02dm:%02ds\n' $((BUILD_TIME/3600)) $((BUILD_TIME%3600/60)) $((BUILD_TIME%60)))

script_echo " "
script_echo "I: Yay! Kernel build is done!"
script_echo "   Kernel build took ${BUILD_TIME_STR}"
script_echo "   File can be found at:"
script_echo "   ${BUILD_KERNEL_OUTPUT}"
rm -f "${BUILD_CONFIG_DIR}/${BUILD_DEVICE_TMP_CONFIG}"
sleep 7
