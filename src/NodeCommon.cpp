//
// Created by Administrator on 2025/5/22.
//

#include "./headers.h"

namespace FCT::JS {
    std::shared_ptr<node::InitializationResult> NodeCommon::g_initializationResultl = nullptr;
    std::unique_ptr<node::MultiIsolatePlatform> NodeCommon::g_platform;
    //MouduleManager<NodeCommon> _nodeCommonManager = MouduleManager<NodeCommon>();
} // namespace FCT::JS