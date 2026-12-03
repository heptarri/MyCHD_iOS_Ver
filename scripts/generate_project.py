#!/usr/bin/env python3
"""Generate a standalone Xcode project, with no third-party generator."""
from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parents[1]
project=root/'MyCHU.xcodeproj';project.mkdir(exist_ok=True)
def uid(s): return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
def q(s):return json.dumps(s,ensure_ascii=False)
objects=[]
def obj(name,body):objects.append(f'\t\t{uid(name)} = {{ {body} }};');return uid(name)
sources=sorted((root/'MyCHU').rglob('*.swift'))
tests=sorted((root/'MyCHUTests').glob('*.swift'))
uitests=sorted((root/'MyCHUUITests').glob('*.swift'))
resources=[root/'MyCHU/Resources/Assets.xcassets']+sorted(p for p in (root/'MyCHU/Resources').iterdir() if p.is_file())
fileids=[];buildsources=[];buildresources=[];testids=[];testbuild=[];uiids=[];uibuild=[]
for path in sources+resources+tests+uitests:
 rel=path.relative_to(root).as_posix();typ='sourcecode.swift' if path.suffix=='.swift' else 'folder.assetcatalog' if path.suffix=='.xcassets' else 'text.plist.xml' if path.suffix=='.xcprivacy' else 'text'
 fid=obj('file:'+rel,f'isa = PBXFileReference; lastKnownFileType = {typ}; path = {q(rel)}; sourceTree = SOURCE_ROOT;')
 bid=obj('build:'+rel,f'isa = PBXBuildFile; fileRef = {fid};')
 if path in uitests:uiids.append(fid);uibuild.append(bid)
 elif path in tests:testids.append(fid);testbuild.append(bid)
 elif path in sources:fileids.append(fid);buildsources.append(bid)
 else:fileids.append(fid);buildresources.append(bid)
appref=obj('appref','isa = PBXFileReference; explicitFileType = wrapper.application; path = MyCHU.app; sourceTree = BUILT_PRODUCTS_DIR;')
uiref=obj('uiref','isa = PBXFileReference; explicitFileType = wrapper.cfbundle; path = MyCHUUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR;')
testref=obj('testref','isa = PBXFileReference; explicitFileType = wrapper.cfbundle; path = MyCHUTests.xctest; sourceTree = BUILT_PRODUCTS_DIR;')
def listing(ids):return '('+','.join(ids)+',)'
obj('main','isa = PBXGroup; children = '+listing([uid('sourcegroup'),uid('testgroup'),uid('uigroup'),uid('products')])+'; sourceTree = "<group>";')
obj('sourcegroup','isa = PBXGroup; name = MyCHU; children = '+listing(fileids)+'; sourceTree = "<group>";')
obj('testgroup','isa = PBXGroup; name = MyCHUTests; children = '+listing(testids)+'; sourceTree = "<group>";')
obj('uigroup','isa = PBXGroup; name = MyCHUUITests; children = '+listing(uiids)+'; sourceTree = "<group>";')
obj('products','isa = PBXGroup; name = Products; children = '+listing([appref,testref,uiref])+'; sourceTree = "<group>";')
for name,kind,ids in [('sources','PBXSourcesBuildPhase',buildsources),('resources','PBXResourcesBuildPhase',buildresources),('frameworks','PBXFrameworksBuildPhase',[]),('testsources','PBXSourcesBuildPhase',testbuild),('testresources','PBXResourcesBuildPhase',[]),('testframeworks','PBXFrameworksBuildPhase',[]),('uisources','PBXSourcesBuildPhase',uibuild),('uiresources','PBXResourcesBuildPhase',[]),('uiframeworks','PBXFrameworksBuildPhase',[])]:
 obj(name,f'isa = {kind}; buildActionMask = 2147483647; files = '+('('+','.join(ids)+',)' if ids else '()')+'; runOnlyForDeploymentPostprocessing = 0;')
obj('proxy',f'isa = PBXContainerItemProxy; containerPortal = {uid("project")}; proxyType = 1; remoteGlobalIDString = {uid("target")}; remoteInfo = MyCHU;')
obj('dependency',f'isa = PBXTargetDependency; target = {uid("target")}; targetProxy = {uid("proxy")};')
obj('target',f'isa = PBXNativeTarget; buildConfigurationList = {uid("targetconfigs")}; buildPhases = {listing([uid("sources"),uid("frameworks"),uid("resources")])}; buildRules = (); dependencies = (); name = MyCHU; productName = MyCHU; productReference = {appref}; productType = "com.apple.product-type.application";')
obj('testtarget',f'isa = PBXNativeTarget; buildConfigurationList = {uid("testconfigs")}; buildPhases = {listing([uid("testsources"),uid("testframeworks"),uid("testresources")])}; buildRules = (); dependencies = {listing([uid("dependency")])}; name = MyCHUTests; productName = MyCHUTests; productReference = {testref}; productType = "com.apple.product-type.bundle.unit-test";')
obj('uitarget',f'isa = PBXNativeTarget; buildConfigurationList = {uid("uiconfigs")}; buildPhases = {listing([uid("uisources"),uid("uiframeworks"),uid("uiresources")])}; buildRules = (); dependencies = {listing([uid("dependency")])}; name = MyCHUUITests; productName = MyCHUUITests; productReference = {uiref}; productType = "com.apple.product-type.bundle.ui-testing";')
projectsettings={'ALWAYS_SEARCH_USER_PATHS':'NO','CLANG_ENABLE_MODULES':'YES','CLANG_ENABLE_OBJC_ARC':'YES','CLANG_WARN_DOCUMENTATION_COMMENTS':'YES','GCC_C_LANGUAGE_STANDARD':'gnu17','IPHONEOS_DEPLOYMENT_TARGET':'18.0','SDKROOT':'iphoneos','SWIFT_VERSION':'5.0','ENABLE_USER_SCRIPT_SANDBOXING':'YES'}
appsettings={'ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','CODE_SIGN_STYLE':'Automatic','CURRENT_PROJECT_VERSION':'1','DEVELOPMENT_TEAM':'','GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'MyCHU/Info.plist','MARKETING_VERSION':'1.0.0','PRODUCT_BUNDLE_IDENTIFIER':'com.example.mychu.native','PRODUCT_NAME':'$(TARGET_NAME)','SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','SUPPORTS_MACCATALYST':'NO','TARGETED_DEVICE_FAMILY':'1,2','SWIFT_EMIT_LOC_STRINGS':'YES','LOCALIZATION_PREFERS_STRING_CATALOGS':'YES'}
testsettings={'BUNDLE_LOADER':'$(TEST_HOST)','CODE_SIGN_STYLE':'Automatic','DEVELOPMENT_TEAM':'','GENERATE_INFOPLIST_FILE':'YES','PRODUCT_BUNDLE_IDENTIFIER':'com.example.mychu.native.tests','PRODUCT_NAME':'$(TARGET_NAME)','TEST_HOST':'$(BUILT_PRODUCTS_DIR)/MyCHU.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/MyCHU','TARGETED_DEVICE_FAMILY':'1,2'}
uisettings={'CODE_SIGN_STYLE':'Automatic','DEVELOPMENT_TEAM':'','GENERATE_INFOPLIST_FILE':'YES','PRODUCT_BUNDLE_IDENTIFIER':'com.example.mychu.native.uitests','PRODUCT_NAME':'$(TARGET_NAME)','TEST_TARGET_NAME':'MyCHU','TARGETED_DEVICE_FAMILY':'1,2'}
for group,base in [('project',projectsettings),('target',appsettings),('test',testsettings),('ui',uisettings)]:
 ids=[]
 for mode in ['Debug','Release']:
  settings=base.copy()
  if group=='project':settings.update({'SWIFT_OPTIMIZATION_LEVEL':'-Onone' if mode=='Debug' else '-O','DEBUG_INFORMATION_FORMAT':'dwarf' if mode=='Debug' else 'dwarf-with-dsym','SWIFT_ACTIVE_COMPILATION_CONDITIONS':'DEBUG' if mode=='Debug' else '', 'ENABLE_TESTABILITY':'YES' if mode=='Debug' else 'NO'})
  ids.append(obj(group+mode,'isa = XCBuildConfiguration; buildSettings = {'+' '.join(f'{k} = {q(v)};' for k,v in settings.items())+'}; name = '+mode+';'))
 obj(group+'configs','isa = XCConfigurationList; buildConfigurations = '+listing(ids)+'; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
obj('project',f'isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = YES; LastSwiftUpdateCheck = 2600; LastUpgradeCheck = 2600; TargetAttributes = {{ {uid("target")} = {{ CreatedOnToolsVersion = 26.0; }}; {uid("testtarget")} = {{ CreatedOnToolsVersion = 26.0; TestTargetID = {uid("target")}; }}; }}; }}; buildConfigurationList = {uid("projectconfigs")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = zh_CN; hasScannedForEncodings = 0; knownRegions = (zh_CN,en,Base,); mainGroup = {uid("main")}; productRefGroup = {uid("products")}; projectDirPath = ""; projectRoot = ""; targets = {listing([uid("target"),uid("testtarget"),uid("uitarget")])};')
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{ archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n'+'\n'.join(objects)+'\n}; rootObject = '+uid('project')+'; }\n')
scheme=project/'xcshareddata/xcschemes';scheme.mkdir(parents=True,exist_ok=True)
def ref(name,id,product):return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid(id)}" BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:MyCHU.xcodeproj"/>'
ui=ref('MyCHUUITests','uitarget','MyCHUUITests.xctest')
app=ref('MyCHU','target','MyCHU.app');test=ref('MyCHUTests','testtarget','MyCHUTests.xctest')
(scheme/'MyCHU.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app}</BuildActionEntry></BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO">{test}</TestableReference><TestableReference skipped="NO">{ui}</TestableReference></Testables></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>''')
workspace=project/'project.xcworkspace';workspace.mkdir(exist_ok=True)
(workspace/'contents.xcworkspacedata').write_text('<?xml version="1.0" encoding="UTF-8"?><Workspace version="1.0"><FileRef location="self:"></FileRef></Workspace>')
print('Generated MyCHU.xcodeproj:',len(sources),'Swift sources,',len(tests),'test files')
