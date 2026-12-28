#include <string>
#include "mixed.h"

int two(void) { return (int)std::string(FROM_CXX_OPTIONS, 'x').size(); }
