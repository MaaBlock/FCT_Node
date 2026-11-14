//
// Created by Administrator on 2025/6/1.
//

#include "headers.h"

namespace FCT::JS {
    Promise::Promise(NodeEnvironment* env, v8::Isolate* isolate): m_isolate(isolate), m_env(env), m_isCreator(true)
    {
        v8::Locker locker(m_isolate);
        v8::HandleScope handleScope(m_isolate);
        v8::Local<v8::Context> context = m_isolate->GetCurrentContext();

        v8::Local<v8::Promise::Resolver> resolver = v8::Promise::Resolver::New(context).ToLocalChecked();
        m_resolver.Reset(m_isolate, resolver);

        v8::Local<v8::Promise> promise = resolver->GetPromise();
        m_promise.Reset(m_isolate, promise);
    }

    Promise::Promise(NodeEnvironment* env, v8::Isolate* isolate, v8::Local<v8::Promise> promise): m_isolate(isolate), m_env(env), m_isCreator(false)
    {
        m_promise.Reset(m_isolate, promise);

        if (m_env) {
            m_env->registerPromise(this);
        }
    }
    Promise::~Promise()
    {
        if (m_env)
        {
            m_env->unregisterPromise(this);
        }
        if (!m_resolver.IsEmpty()) {
            m_resolver.Reset();
        }
        if (!m_promise.IsEmpty()) {
            m_promise.Reset();
        }
    }

    Promise::Promise(Promise&& other) noexcept
        : m_isolate(other.m_isolate),
          m_env(other.m_env),
          m_promise(std::move(other.m_promise)),
          m_resolver(std::move(other.m_resolver)),
          m_isCreator(other.m_isCreator)
    {
        if (m_env) {
            m_env->unregisterPromise(&other);
            m_env->registerPromise(this);
        }
        other.m_env = nullptr;
        other.m_isolate = nullptr;
    }

    Promise& Promise::operator=(Promise&& other) noexcept
    {
        if (this != &other) {
            if (m_env) {
                m_env->unregisterPromise(this);
            }
            m_resolver.Reset();
            m_promise.Reset();

            m_isolate = other.m_isolate;
            m_env = other.m_env;
            m_isCreator = other.m_isCreator;
            m_resolver = std::move(other.m_resolver);
            m_promise = std::move(other.m_promise);

            if (m_env) {
                m_env->unregisterPromise(&other);
                m_env->registerPromise(this);
            }
            other.m_env = nullptr;
            other.m_isolate = nullptr;
        }
        return *this;
    }

    v8::Local<v8::Promise> Promise::getLocalPromise() const
    {
        return m_promise.IsEmpty() ? v8::Local<v8::Promise>() : m_promise.Get(m_isolate);
    }

    v8::Local<v8::Promise::Resolver> Promise::getLocalResolver() const
    {
        return m_resolver.IsEmpty() ? v8::Local<v8::Promise::Resolver>() : m_resolver.Get(m_isolate);
    }

    PromiseState Promise::getState() const
    {
        v8::Locker locker(m_isolate);
        v8::HandleScope handleScope(m_isolate);

        v8::Local<v8::Promise> promise = getLocalPromise();
        if (promise.IsEmpty()) {
            return PromiseState::pending;
        }

        if (promise->State() == v8::Promise::kPending) {
            return PromiseState::pending;
        } else if (promise->State() == v8::Promise::kFulfilled) {
            return PromiseState::fulfilled;
        } else { // v8::Promise::kRejected
            return PromiseState::rejected;
        }
    }

    bool Promise::isSettled() const
    {
        PromiseState state = getState();
        return state == PromiseState::fulfilled || state == PromiseState::rejected;
    }

    bool Promise::isFulfilled() const
    {
        return getState() == PromiseState::fulfilled;
    }

    bool Promise::isRejected() const
    {
        return getState() == PromiseState::rejected;
    }

    std::string Promise::getError() const
    {
        if (!isRejected()) {
            throw std::runtime_error("Cannot get error: Promise is not rejected");
        }

        v8::Locker locker(m_isolate);
        v8::HandleScope handleScope(m_isolate);

        v8::Local<v8::Promise> promise = getLocalPromise();
        v8::Local<v8::Value> result = promise->Result();

        v8::String::Utf8Value utf8Value(m_isolate, result);
        return std::string(*utf8Value, utf8Value.length());
    }

    bool Promise::wait(int timeoutMs)
    {
        auto startTime = std::chrono::steady_clock::now();

        while (!isSettled()) {

            if (timeoutMs >= 0) {
                auto now = std::chrono::steady_clock::now();
                auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(now - startTime).count();
                if (elapsed >= timeoutMs) {
                    return false;
                }
            }

            std::this_thread::sleep_for(std::chrono::milliseconds(1));
        }

        return true;
    }
} // namespace FCT::JS
