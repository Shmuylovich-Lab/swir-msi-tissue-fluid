function tests = test_startup_swir
%TEST_STARTUP_SWIR Check startup paths for the code-only and full layouts.
tests = functiontests(localfunctions);
end

function testOptionalProjectPaths(testCase)
projectRoot = string(char(java.io.File(tempname).getCanonicalPath()));
mkdir(fullfile(projectRoot,'code','vendor'));
originalPath = path;
previousWarning = warning('off','swir:Dependencies');
cleanup = onCleanup(@() restoreSession(projectRoot,originalPath,previousWarning)); %#ok<NASGU>

verifyWarningFree(testCase,@() startup_swir(projectRoot));
paths = split(string(path),pathsep);
verifyTrue(testCase,ismember(fullfile(projectRoot,'code','vendor'),paths));

figureDir = fullfile(projectRoot,'code','figures');
guiDir = fullfile(projectRoot,'guis');
mkdir(figureDir);
mkdir(guiDir);
verifyWarningFree(testCase,@() startup_swir(projectRoot));
paths = split(string(path),pathsep);
verifyTrue(testCase,all(ismember([figureDir,guiDir],paths)));
end

function restoreSession(projectRoot,originalPath,previousWarning)
path(originalPath);
warning(previousWarning);
rmdir(projectRoot,'s');
end
